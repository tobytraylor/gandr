/* Linux development proof. Application state and rendering stay in Goose.
 * No Goose references cross runtimes. Every export runs on this loop thread.
 * Successful runtimes stay mapped until reverse-order shutdown: their process
 * signal handlers form a stack. This is deliberately not arbitrary dlclose. */
#include <dlfcn.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#define GM_CAPACITY 16
#define GM_PACKET 16384
typedef struct { uint8_t *data; int64_t len; } gm_slice;
typedef struct {
    void *library;
    char path[4097];
    void (*stop)(void);
    int64_t (*abi)(void), (*schema)(void);
    const uint8_t *(*identity)(int64_t *);
    bool (*start)(int64_t, int64_t, bool);
    int32_t (*phase)(int64_t);
    const uint8_t *(*packet)(int64_t, int64_t *);
    bool (*ack)(int64_t), (*complete)(int64_t), (*close)(int64_t);
} gm_module;
static gm_module gm_modules[GM_CAPACITY];
static int32_t gm_count;

/* Caller verifies native/Wasm content hashes before loading a candidate. */
int32_t gm_load(gm_slice path, gm_slice identity, int64_t schema) {
    if (path.len <= 0 || path.len > 4096 ||
        identity.len != 64 || memchr(path.data, 0, (size_t)path.len)) return -1;
    char name[4097]; memcpy(name, path.data, (size_t)path.len); name[path.len] = 0;
    // Returning to a retained generation reuses its runtime. A second dlopen
    // of the same image would not install a new handler and would break LIFO.
    for (int32_t i = 0; i < gm_count; i++) {
        int64_t len = 0; const uint8_t *bytes = gm_modules[i].identity(&len);
        if (!strcmp(gm_modules[i].path, name)) {
            // Never call init/exit again on an already retained image, even
            // when supplied metadata disagrees: that would tear down live jobs.
            return len == 64 && bytes && !memcmp(bytes, identity.data, 64) &&
                gm_modules[i].schema() == schema ? i + 1 : -3;
        }
    }
    if (gm_count == GM_CAPACITY) return -1;
    gm_module m = {0}; memcpy(m.path, name, (size_t)path.len + 1); m.library = dlopen(name, RTLD_NOW | RTLD_LOCAL);
    if (!m.library) return -2;
    void (*init)(int, char **) = dlsym(m.library, "goose_init");
#define GM_SYMBOL(field, symbol) do { *(void **)(&m.field) = dlsym(m.library, symbol); if (!m.field) goto reject; } while (0)
    GM_SYMBOL(stop, "goose_exit"); GM_SYMBOL(abi, "route_abi");
    GM_SYMBOL(schema, "route_schema"); GM_SYMBOL(identity, "route_identity");
    GM_SYMBOL(start, "route_start"); GM_SYMBOL(phase, "route_phase");
    GM_SYMBOL(packet, "route_packet"); GM_SYMBOL(ack, "route_ack");
    GM_SYMBOL(complete, "route_complete"); GM_SYMBOL(close, "route_close");
#undef GM_SYMBOL
    if (!init) goto reject;
    init(0, NULL);
    int64_t len = 0; const uint8_t *bytes = m.identity(&len);
    if (m.abi() != 1 || m.schema() != schema || len != 64 || !bytes ||
        memcmp(bytes, identity.data, 64)) {
        /* A rejected candidate is still topmost, so LIFO cleanup is safe. */
        m.stop(); goto reject;
    }
    gm_modules[gm_count++] = m;
    return gm_count;
reject:
    dlclose(m.library); return -3;
}
static gm_module *gm_at(int32_t slot) {
    return slot > 0 && slot <= gm_count ? &gm_modules[slot - 1] : NULL;
}
bool gm_start(int32_t slot, int64_t id, int64_t value, bool delayed) {
    gm_module *m = gm_at(slot); return m && m->start(id, value, delayed);
}
int32_t gm_phase(int32_t slot, int64_t id) {
    gm_module *m = gm_at(slot); return m ? m->phase(id) : -1;
}
int64_t gm_packet(int32_t slot, int64_t id, gm_slice destination) {
    gm_module *m = gm_at(slot); if (!m) return -1;
    int64_t len = 0; const uint8_t *data = m->packet(id, &len);
    if (len < 0 || len > GM_PACKET || len > destination.len || (len && !data)) return -1;
    if (len) memcpy(destination.data, data, (size_t)len);
    return len;
}
bool gm_ack(int32_t slot, int64_t id) { gm_module *m = gm_at(slot); return m && m->ack(id); }
bool gm_complete(int32_t slot, int64_t id) { gm_module *m = gm_at(slot); return m && m->complete(id); }
bool gm_close(int32_t slot, int64_t id) { gm_module *m = gm_at(slot); return m && m->close(id); }
int32_t gm_loaded(void) { return gm_count; }
/* Host must first drain/cancel every request, and must run on init's thread. */
void gm_shutdown(void) {
    while (gm_count) {
        gm_module *m = &gm_modules[--gm_count];
        m->stop(); dlclose(m->library); memset(m, 0, sizeof(*m));
    }
}
