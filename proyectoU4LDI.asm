INCLUDE Irvine32.inc
; APIs adicionales (las funciones de archivos ya estan en Irvine32)
IFNDEF GetLogicalDrives
GetLogicalDrives PROTO STDCALL
ENDIF
IFNDEF GetPrivateProfileStringA
GetPrivateProfileStringA PROTO STDCALL :DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD
ENDIF
IFNDEF GetPrivateProfileIntA
GetPrivateProfileIntA PROTO STDCALL :DWORD,:DWORD,:DWORD,:DWORD
ENDIF
IFNDEF GetFileAttributesA
GetFileAttributesA PROTO STDCALL :DWORD
ENDIF
IFNDEF FlushFileBuffers
FlushFileBuffers PROTO STDCALL :DWORD
ENDIF

.data
rutaIni BYTE 'A:\sensor.ini',0
rutaCsv BYTE 'A:\lecturas.csv',0
rutaSalida BYTE 'A:\resultados.csv',0
nombreSeccion BYTE 'sensor',0
claveSitio BYTE 'SITIO',0
claveIntervalo BYTE 'INTERVALO_MS',0
vacio BYTE 0
sitio BYTE 64 DUP(0)
intervaloMs DWORD 0
mascaraAnterior DWORD 0
mascaraActual DWORD 0
mascaraNueva DWORD 0
mascaraActiva DWORD 0
manejadorEntrada DWORD -1
manejadorSalida DWORD -1
bytesRecibidos DWORD 0
bytesEscritos DWORD 0
unByte BYTE 0
bufferLinea BYTE 128 DUP(0)
longitudLinea DWORD 0
numero DWORD 0
bufferNumero BYTE 11 DUP(0)
punteroNumero DWORD 0
longitudNumero DWORD 0
msgEsperaUSB BYTE 'Esperando memoria USB...',0
msgDeteccion BYTE 'USB detectada: ',0
msgLeyendo BYTE 'Leyendo archivo...',0
msgLectura BYTE 'Lectura ',0
msgDosPuntos BYTE ': ',0
msgUnidad BYTE ' C',0
msgFinal BYTE 'Proceso terminado. Puede retirar la USB.',0
errorApertura BYTE 'Error al abrir lecturas.csv',0
errorLectura BYTE 'Error al leer lecturas.csv o formato invalido',0
errorEscritura BYTE 'Error al escribir resultados.csv',0
errorPerfil BYTE 'Error en sensor.ini',0
encabezado BYTE 'ESTACION DE MONITOREO USB - UNIDAD 4',0
encabezadoCsv BYTE 'temperatura_c',0
encabezadoSalida BYTE 'sitio,numero,temperatura_c',13,10
coma BYTE ','
saltoLinea BYTE 13,10
espacios BYTE 78 DUP(' '),0

.code
; EAX = atributo, EDX = mensaje. Se limpia toda la consola y se conserva la posicion del mensaje.
MostrarEstado PROC USES eax edx
    push eax
    push edx
    ; Aplicar el atributo a toda la consola
    call SetTextColor
    call Clrscr
    mov dh,0
    mov dl,0
    call Gotoxy
    mov edx,OFFSET encabezado
    call WriteString
    mov dh,3
    mov dl,0
    call Gotoxy
    pop edx
    pop eax
    call SetTextColor
    call WriteString
    ret
MostrarEstado ENDP

; Lee una fila byte a byte. EAX: 1=fila, 0=fin, -1=error.
; Acepta CRLF, LF y ultima fila sin salto de linea.
LeerLinea PROC USES ebx ecx edx
    mov longitudLinea,0
siguienteByte:
    INVOKE ReadFile,manejadorEntrada,ADDR unByte,1,ADDR bytesRecibidos,0
    test eax,eax
    jz lineaIncorrecta
    cmp bytesRecibidos,0
    je finArchivo
    cmp bytesRecibidos,1
    jne lineaIncorrecta
    mov al,unByte
    cmp al,10
    je lineaCompleta
    cmp al,13
    je siguienteByte
    cmp al,0
    je lineaIncorrecta
    mov ebx,longitudLinea
    cmp ebx,127
    jae lineaIncorrecta
    mov bufferLinea[ebx],al
    inc longitudLinea
    jmp siguienteByte
finArchivo:
    cmp longitudLinea,0
    je finSinLinea
lineaCompleta:
    mov ebx,longitudLinea
    mov bufferLinea[ebx],0
    mov eax,1
    ret
finSinLinea:
    xor eax,eax
    ret
lineaIncorrecta:
    mov eax,-1
    ret
LeerLinea ENDP

; Valida decimal con signo opcional, al menos un digito y punto opcional.
ValidarTemperatura PROC USES esi ecx edx
    mov esi,OFFSET bufferLinea
    xor ecx,ecx
    xor edx,edx
    cmp BYTE PTR [esi],'-'
    je omitirSigno
    cmp BYTE PTR [esi],'+'
    jne recorrerTemperatura
omitirSigno:
    inc esi
recorrerTemperatura:
    mov al,[esi]
    test al,al
    jz finTemperatura
    cmp al,'.'
    jne digitoTemperatura
    cmp edx,0
    jne temperaturaInvalida
    cmp ecx,0
    je temperaturaInvalida
    mov edx,1
    xor ecx,ecx
    jmp avanzarTemperatura
digitoTemperatura:
    cmp al,'0'
    jb temperaturaInvalida
    cmp al,'9'
    ja temperaturaInvalida
    inc ecx
avanzarTemperatura:
    inc esi
    jmp recorrerTemperatura
finTemperatura:
    test ecx,ecx
    jz temperaturaInvalida
    mov eax,1
    ret
temperaturaInvalida:
    xor eax,eax
    ret
ValidarTemperatura ENDP

; EDX=direccion del buffer, ECX=longitud. EAX=1 solo si se escribio todo.
EscribirVerificado PROC USES ecx edx
    LOCAL cantidadEsperada:DWORD
    mov cantidadEsperada,ecx
    INVOKE WriteFile,manejadorSalida,edx,ecx,ADDR bytesEscritos,0
    test eax,eax
    jz escrituraIncorrecta
    mov ecx,cantidadEsperada
    cmp bytesEscritos,ecx
    jne escrituraIncorrecta
    mov eax,1
    ret
escrituraIncorrecta:
    xor eax,eax
    ret
EscribirVerificado ENDP

; Convierte el numero consecutivo a ASCII para el CSV.
FormatearNumero PROC USES eax ebx ecx edx edi
    mov edi,OFFSET bufferNumero+10
    mov BYTE PTR [edi],0
    mov eax,numero
    mov ebx,10
    xor ecx,ecx
convertirDigito:
    xor edx,edx
    div ebx
    add dl,'0'
    dec edi
    mov [edi],dl
    inc ecx
    test eax,eax
    jnz convertirDigito
    mov punteroNumero,edi
    mov longitudNumero,ecx
    ret
FormatearNumero ENDP

GuardarFila PROC
    mov edx,OFFSET sitio
    xor ecx,ecx
longitudSitio:
    cmp BYTE PTR [edx+ecx],0
    je finLongitudSitio
    inc ecx
    jmp longitudSitio
finLongitudSitio:
    call EscribirVerificado
    test eax,eax
    jz finFila
    mov edx,OFFSET coma
    mov ecx,1
    call EscribirVerificado
    test eax,eax
    jz finFila
    mov edx,punteroNumero
    mov ecx,longitudNumero
    call EscribirVerificado
    test eax,eax
    jz finFila
    mov edx,OFFSET coma
    mov ecx,1
    call EscribirVerificado
    test eax,eax
    jz finFila
    mov edx,OFFSET bufferLinea
    mov ecx,longitudLinea
    call EscribirVerificado
    test eax,eax
    jz finFila
    mov edx,OFFSET saltoLinea
    mov ecx,2
    call EscribirVerificado
finFila:
    ret
GuardarFila ENDP

CerrarArchivos PROC
    cmp manejadorEntrada,-1
    je cerrarSalida
    INVOKE CloseHandle,manejadorEntrada
    mov manejadorEntrada,-1
cerrarSalida:
    cmp manejadorSalida,-1
    je archivosCerrados
    INVOKE CloseHandle,manejadorSalida
    mov manejadorSalida,-1
archivosCerrados:
    ret
CerrarArchivos ENDP

ProcesarSesion PROC
    INVOKE GetPrivateProfileStringA,ADDR nombreSeccion,ADDR claveSitio,ADDR vacio,ADDR sitio,SIZEOF sitio,ADDR rutaIni
    test eax,eax
    jz perfilIncorrecto
    cmp eax,SIZEOF sitio-1
    jae perfilIncorrecto
    ; Evita separadores CSV en el sitio.
    mov esi,OFFSET sitio
revisarSitio:
    mov al,[esi]
    test al,al
    jz sitioValido
    cmp al,','
    je perfilIncorrecto
    cmp al,34
    je perfilIncorrecto
    inc esi
    jmp revisarSitio
sitioValido:
    INVOKE GetPrivateProfileIntA,ADDR nombreSeccion,ADDR claveIntervalo,0,ADDR rutaIni
    test eax,eax
    jle perfilIncorrecto
    mov intervaloMs,eax
    mov eax,cyan+(black*16)
    mov edx,OFFSET msgDeteccion
    call MostrarEstado
    mov edx,OFFSET sitio
    call WriteString
    mov eax,2000
    call Delay
    mov eax,white+(blue*16)
    mov edx,OFFSET msgLeyendo
    call MostrarEstado
    mov eax,3000
    call Delay
    mov edx,OFFSET rutaCsv
    call OpenInputFile
    cmp eax,-1
    je aperturaIncorrecta
    mov manejadorEntrada,eax
    call LeerLinea
    cmp eax,1
    jne lecturaIncorrecta
    mov esi,OFFSET bufferLinea
    mov edi,OFFSET encabezadoCsv
compararEncabezado:
    mov al,[esi]
    cmp al,[edi]
    jne lecturaIncorrecta
    test al,al
    jz encabezadoValido
    inc esi
    inc edi
    jmp compararEncabezado
encabezadoValido:
    mov edx,OFFSET rutaSalida
    call CreateOutputFile
    cmp eax,-1
    je salidaIncorrecta
    mov manejadorSalida,eax
    mov edx,OFFSET encabezadoSalida
    mov ecx,SIZEOF encabezadoSalida
    call EscribirVerificado
    test eax,eax
    jz salidaIncorrecta
    mov numero,0
siguienteFila:
    call LeerLinea
    cmp eax,-1
    je lecturaIncorrecta
    test eax,eax
    jz procesoExitoso
    cmp longitudLinea,0
    je siguienteFila
    call ValidarTemperatura
    test eax,eax
    jz lecturaIncorrecta
    mov eax,intervaloMs
    call Delay
    inc numero
    call FormatearNumero
    mov eax,lightGreen+(black*16)
    mov edx,OFFSET msgLectura
    call MostrarEstado
    mov eax,numero
    call WriteDec
    mov edx,OFFSET msgDosPuntos
    call WriteString
    mov edx,OFFSET bufferLinea
    call WriteString
    mov edx,OFFSET msgUnidad
    call WriteString
    call GuardarFila
    test eax,eax
    jz salidaIncorrecta
    jmp siguienteFila
procesoExitoso:
    cmp numero,0
    je lecturaIncorrecta
    mov eax,intervaloMs
    call Delay
    INVOKE FlushFileBuffers,manejadorSalida
    test eax,eax
    jz salidaIncorrecta
    call CerrarArchivos
    mov eax,lightGreen+(black*16)
    mov edx,OFFSET msgFinal
    call MostrarEstado
    ret
perfilIncorrecto:
    mov edx,OFFSET errorPerfil
    jmp estadoError
aperturaIncorrecta:
    mov edx,OFFSET errorApertura
    jmp estadoError
lecturaIncorrecta:
    mov edx,OFFSET errorLectura
    jmp estadoError
salidaIncorrecta:
    mov edx,OFFSET errorEscritura
estadoError:
    push edx
    call CerrarArchivos
    pop edx
    mov eax,lightRed+(black*16)
    call MostrarEstado
    ret
ProcesarSesion ENDP

main PROC
    mov eax,lightGray+(black*16)
    call SetTextColor
    call Clrscr
    mov edx,OFFSET encabezado
    call WriteString
    INVOKE GetLogicalDrives
    mov mascaraAnterior,eax
esperando:
    mov eax,lightGray+(black*16)
    mov edx,OFFSET msgEsperaUSB
    call MostrarEstado
consultarUnidades:
    mov eax,300
    call Delay
    INVOKE GetLogicalDrives
    test eax,eax
    jz consultarUnidades
    mov mascaraActual,eax
    mov ecx,mascaraAnterior
    not ecx
    and ecx,eax
    mov mascaraNueva,ecx
    mov mascaraAnterior,eax
recorrerUnidades:
    cmp mascaraNueva,0
    je consultarUnidades
    bsf ecx,mascaraNueva
    btr mascaraNueva,ecx
    mov eax,1
    shl eax,cl
    mov mascaraActiva,eax
    add cl,'A'
    mov rutaIni,cl
    mov rutaCsv,cl
    mov rutaSalida,cl
    INVOKE GetFileAttributesA,ADDR rutaIni
    cmp eax,-1
    je recorrerUnidades
    test eax,10h
    jnz recorrerUnidades
    call ProcesarSesion
esperarRetiro:
    mov eax,300
    call Delay
    INVOKE GetLogicalDrives
    test eax,eax
    jz esperarRetiro
    test eax,mascaraActiva
    jnz esperarRetiro
    ; No reprocesar unidades que ya estaban conectadas.
    mov mascaraAnterior,eax
    jmp esperando
main ENDP
END main