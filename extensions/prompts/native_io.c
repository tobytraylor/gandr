#include <errno.h>
#include <stdio.h>
#include <string.h>
#include "goose.h"

/* The generated Goose header supplies gs_rref and gs_bld_append. */
int native_line(gs_rref out) {
    int c;
    int count = 0;
    for (;;) {
        c = fgetc(stdin);
        if (c == '\n') return 1;
        if (c == EOF) {
            if (ferror(stdin)) { clearerr(stdin); return -1; }
            return count == 0 ? 0 : 1;
        }
        unsigned char byte = (unsigned char)c;
        gs_bld_append(out, &byte, 1);
        count++;
    }
}
