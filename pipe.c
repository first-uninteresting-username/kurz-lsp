/* Messages between an editor and the server: each has a header with its length, then that many bytes. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#ifdef _WIN32
#include <fcntl.h>
#include <io.h>
#endif

static void use_bytes(void) {
#ifdef _WIN32
    static int done;
    if (done) return;
    done = 1;
    _setmode(_fileno(stdin), _O_BINARY);
    _setmode(_fileno(stdout), _O_BINARY);
#endif
}

/* The next message, or "" when the editor has closed the input */
const char *kurz_lsp_read(void) {
    static char *message;
    char line[256];
    long length = -1;
    use_bytes();
    while (fgets(line, sizeof line, stdin)) {
        if (line[0] == '\r' || line[0] == '\n') {
            if (length > 0) break;
            continue;
        }
        if (!strncmp(line, "Content-Length:", 15)) length = strtol(line + 15, NULL, 10);
    }
    if (length <= 0 || length > 1L << 30 || feof(stdin)) return "";
    free(message);
    message = malloc((size_t)length + 1);
    if (!message || fread(message, 1, (size_t)length, stdin) != (size_t)length) return "";
    message[length] = '\0';
    return message;
}

void kurz_lsp_write(const char *message) {
    use_bytes();
    printf("Content-Length: %zu\r\n\r\n", strlen(message));
    fputs(message, stdout);
    fflush(stdout);
}

static int digit(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    return c >= 'A' && c <= 'F' ? c - 'A' + 10 : -1;
}

/* Turns each %20 of an address back into its byte */
const char *kurz_lsp_decode(const char *address) {
    static char *path;
    free(path);
    path = malloc(strlen(address) + 1);
    if (!path) return "";
    char *end = path;
    for (const char *at = address; *at; at++) {
        if (*at == '%' && digit(at[1]) >= 0 && digit(at[2]) >= 0 && (digit(at[1]) || digit(at[2]))) {
            *end++ = (char)(digit(at[1]) * 16 + digit(at[2]));
            at += 2;
        } else *end++ = *at;
    }
    *end = '\0';
    return path;
}
