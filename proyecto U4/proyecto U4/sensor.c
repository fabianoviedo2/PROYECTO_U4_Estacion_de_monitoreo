#include <stdio.h>
#include <string.h>

/* El inicio de C inicializa la biblioteca estandar antes de llamar a MASM. */
extern void __stdcall EjecutarEstacion(void);
int main(void)
{
    EjecutarEstacion();
    return 0;
}

/* Lee el perfil con funciones estandar de C. */
int __stdcall LeerPerfil(const char* ruta, char* sitio,
    unsigned long capacidad, unsigned long* intervalo)
{
    FILE* archivo = NULL;
    char linea[256];
    char* texto;
    unsigned long valor = 0, digito;
    int seccion = 0, tieneSitio = 0, tieneIntervalo = 0, correcto = 1;
    if (fopen_s(&archivo, ruta, "r") != 0 || !archivo) return 0;
    while (fgets(linea, sizeof linea, archivo)) {
        size_t n = strlen(linea);
        if (n == sizeof linea - 1 && linea[n - 1] != '\n') { correcto = 0; break; }
        linea[strcspn(linea, "\r\n")] = '\0';
        if (linea[0] == '[') {
            seccion = strcmp(linea, "[sensor]") == 0;
            continue;
        }
        if (!seccion) continue;
        if (strncmp(linea, "SITIO=", 6) == 0) {
            texto = linea + 6;
            n = strlen(texto);
            if (!n || n >= capacidad || strpbrk(texto, ",\"")) { correcto = 0; break; }
            memcpy(sitio, texto, n + 1);
            tieneSitio = 1;
        }
        else if (strncmp(linea, "INTERVALO_MS=", 13) == 0) {
            texto = linea + 13;
            valor = 0;
            if (!*texto) { correcto = 0; break; }
            while (*texto) {
                if (*texto < '0' || *texto > '9') { correcto = 0; break; }
                digito = (unsigned long)(*texto++ - '0');
                if (valor > (2147483647UL - digito) / 10UL) { correcto = 0; break; }
                valor = valor * 10UL + digito;
            }
            if (!correcto || !valor) { correcto = 0; break; }
            tieneIntervalo = 1;
        }
    }
    if (ferror(archivo)) correcto = 0;
    if (fclose(archivo) != 0) correcto = 0;
    if (!correcto || !tieneSitio || !tieneIntervalo) return 0;
    *intervalo = valor;
    return 1;
}

/* Valida sin convertir a flotante: conserva exactamente el texto del CSV. */
int __stdcall ValidarTemperatura(const char* s)
{
    if (*s == '+' || *s == '-') ++s;
    if (*s < '0' || *s > '9') return 0;
    while (*s >= '0' && *s <= '9') ++s;
    if (*s == '.') {
        ++s;
        if (*s < '0' || *s > '9') return 0;
        while (*s >= '0' && *s <= '9') ++s;
    }
    return *s == '\0';
}