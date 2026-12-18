/* OS-only paths and private transaction creation for the Goose SDK manager. */
#define _GNU_SOURCE
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <stdio.h>
typedef struct { unsigned char *data; long long len; } SdkSlice;
long long gandr_sdk_path(SdkSlice path, SdkSlice out) {
    if (path.len <= 0 || path.len >= 8192 || out.len < 8192) return -1;
    char input[8192], resolved[8192];
    memcpy(input, path.data, (size_t)path.len); input[path.len] = 0;
    if (!realpath(input, resolved)) return -1;
    size_t n = strlen(resolved); if (n >= (size_t)out.len) return -1;
    memcpy(out.data, resolved, n); return (long long)n;
}
long long gandr_sdk_temp(SdkSlice parent, SdkSlice out) {
    if (parent.len <= 0 || parent.len > 8100 || out.len < 8192) return -1;
    char name[8192]; memcpy(name,parent.data,(size_t)parent.len);
    memcpy(name+parent.len,"/txn.XXXXXX",12);
    if (!mkdtemp(name)) return -1;
    size_t n=strlen(name); memcpy(out.data,name,n); return (long long)n;
}
