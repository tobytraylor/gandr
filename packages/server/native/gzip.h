/* Separate Goose image: a callback into the application runtime would reenter. */
#ifndef GANDR_NATIVE_GZIP_H
#define GANDR_NATIVE_GZIP_H
#include <dlfcn.h>
#include <stdint.h>
#include <stddef.h>
#include <string.h>
#include <unistd.h>
#include <stdlib.h>
typedef struct { const uint8_t *data; int64_t len; } GandrGzipSlice;
static struct {
    int attempted, ready; void *library; unsigned active;
    void (*init)(int, char **), (*stop)(void);
    int64_t (*abi)(void), (*slots)(void);
    uint8_t (*open)(int32_t, int32_t, int32_t), (*write)(int32_t, GandrGzipSlice);
    uint8_t (*flush)(int32_t), (*finish)(int32_t);
    const uint8_t *(*output)(int32_t, int64_t *);
    void (*close)(int32_t);
} gandr_gzip;
static void gandr_gzip_shutdown(void) {
    if (!gandr_gzip.ready) return;
    for (int i = 0; i < 8; ++i) if (gandr_gzip.active & (1u << i)) gandr_gzip.close(i);
    gandr_gzip.active = 0; gandr_gzip.ready = 0;
    gandr_gzip.stop();
#if !defined(GANDR_STATIC_GZIP)
    dlclose(gandr_gzip.library);
#endif
    gandr_gzip.library = NULL;
}
static int gandr_gzip_available(void) {
    if (gandr_gzip.attempted) return gandr_gzip.ready;
    gandr_gzip.attempted = 1;
#if defined(GANDR_STATIC_GZIP)
    /* The aliases keep the host wrapper names private while binding the
       generated Goose module's direct exports in this translation unit. */
    extern void gandr_gzip_runtime_init(int, char **);
    extern void gandr_gzip_runtime_exit(void);
    extern int64_t gandr_gzip_static_abi(void);
    extern int64_t gandr_gzip_static_slots(void);
    extern uint8_t gandr_gzip_static_open(int32_t, int32_t, int32_t);
    extern uint8_t gandr_gzip_static_write(int32_t, GandrGzipSlice);
    extern uint8_t gandr_gzip_static_flush(int32_t);
    extern uint8_t gandr_gzip_static_finish(int32_t);
    extern const uint8_t *gandr_gzip_static_output(int32_t, int64_t *);
    extern void gandr_gzip_static_close(int32_t);
    gandr_gzip.library = NULL;
    gandr_gzip.init = gandr_gzip_runtime_init;
    gandr_gzip.stop = gandr_gzip_runtime_exit;
    gandr_gzip.abi = gandr_gzip_static_abi;
    gandr_gzip.slots = gandr_gzip_static_slots;
    gandr_gzip.open = gandr_gzip_static_open;
    gandr_gzip.write = gandr_gzip_static_write;
    gandr_gzip.flush = gandr_gzip_static_flush;
    gandr_gzip.finish = gandr_gzip_static_finish;
    gandr_gzip.output = gandr_gzip_static_output;
    gandr_gzip.close = gandr_gzip_static_close;
    gandr_gzip.init(0, NULL);
    if (gandr_gzip.abi() != 2 || gandr_gzip.slots() != 8) {
        gandr_gzip.stop();
        return 0;
    }
    gandr_gzip.ready = 1; atexit(gandr_gzip_shutdown); return 1;
#else
    char filename[4096]; ssize_t size = readlink("/proc/self/exe", filename, sizeof filename - 32);
    if (size <= 0) return 0;
    filename[size] = 0; char *slash = strrchr(filename, '/'); if (!slash) return 0;
    memcpy(slash + 1, "gandr-gzip.so", sizeof "gandr-gzip.so");
    gandr_gzip.library = dlopen(filename, RTLD_NOW | RTLD_LOCAL);
    if (!gandr_gzip.library) return 0;
#define GANDR_GZIP_SYMBOL(field, name) do { \
    *(void **)(&gandr_gzip.field) = dlsym(gandr_gzip.library, name); \
    if (!gandr_gzip.field) goto rejected; \
} while (0)
    GANDR_GZIP_SYMBOL(init, "goose_init"); GANDR_GZIP_SYMBOL(stop, "goose_exit");
    GANDR_GZIP_SYMBOL(abi, "gandr_gzip_abi"); GANDR_GZIP_SYMBOL(slots, "gandr_gzip_slots");
    GANDR_GZIP_SYMBOL(open, "gandr_gzip_open"); GANDR_GZIP_SYMBOL(write, "gandr_gzip_write");
    GANDR_GZIP_SYMBOL(flush, "gandr_gzip_flush"); GANDR_GZIP_SYMBOL(finish, "gandr_gzip_finish");
    GANDR_GZIP_SYMBOL(output, "gandr_gzip_output"); GANDR_GZIP_SYMBOL(close, "gandr_gzip_close");
#undef GANDR_GZIP_SYMBOL
    gandr_gzip.init(0, NULL);
    if (gandr_gzip.abi() != 2 || gandr_gzip.slots() != 8) { gandr_gzip.stop(); goto rejected; }
    gandr_gzip.ready = 1; atexit(gandr_gzip_shutdown); return 1;
rejected:
    dlclose(gandr_gzip.library); gandr_gzip.library = NULL; return 0;
#endif
}
static int gandr_gzip_open(int format) {
    if (!gandr_gzip_available()) return -1;
    for (int slot = 0; slot < 8; ++slot) if (!(gandr_gzip.active & (1u << slot))) {
        if (!gandr_gzip.open(slot, 3, format)) return -1;
        gandr_gzip.active |= 1u << slot; return slot;
    }
    return -1;
}
static void gandr_gzip_close(int slot) {
    if (slot < 0 || slot >= 8 || !(gandr_gzip.active & (1u << slot))) return;
    gandr_gzip.close(slot); gandr_gzip.active &= ~(1u << slot);
}
static int gandr_gzip_write(int slot, const unsigned char *input, size_t size,
                            int finish, unsigned char *out, size_t capacity, size_t *written) {
    *written = 0;
    if (slot < 0 || slot >= 8 || !(gandr_gzip.active & (1u << slot)) || size > 16384) return 0;
    if (!gandr_gzip.write(slot, (GandrGzipSlice){input, (int64_t)size}) ||
        !(finish ? gandr_gzip.finish(slot) : gandr_gzip.flush(slot))) return 0;
    int64_t length = 0; const uint8_t *bytes = gandr_gzip.output(slot, &length);
    if (length < 0 || (uint64_t)length > capacity || (length && !bytes)) return 0;
    if (length) memcpy(out, bytes, (size_t)length);
    *written = (size_t)length; return 1;
}
#endif
