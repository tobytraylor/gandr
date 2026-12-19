/* B333 page ABI2: all calls use the host loop thread. Goose state stays in each
 * self-contained image; only scalar fields and immediately copied bytes cross.
 * Retirement removes only the newest idle runtime, preserving the OS handler
 * chain. A candidate is validated before the previous tail is retired. */
#include "goose.h"
#include <dlfcn.h>
#include <stdint.h>
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>
#define PAGE_CAP 16
#define PAGE_BYTES (2 * 1024 * 1024)
typedef struct { const uint8_t *data; int64_t len; } page_slice;
typedef struct {
    void *library; char path[4097]; char identity[65]; int64_t schema;
    void (*init)(int, char **), (*stop)(void);
    int64_t (*abi)(void), (*schema_fn)(void);
    const uint8_t *(*identity_fn)(int64_t *);
    bool (*prepare)(const uint8_t *, int64_t);
    const uint8_t *(*bytes)(int32_t, int64_t *);
} PageImage;
static PageImage page_images[PAGE_CAP];
static int32_t page_count;
static bool page_exit_registered;
void gm_page_shutdown(void) {
    while (page_count) {
        PageImage *p = &page_images[--page_count];
        p->stop(); dlclose(p->library); memset(p, 0, sizeof(*p));
    }
}
/* Program exit must retire the page runtimes before the host runtime exits.
 * Hosts can also call shutdown explicitly once transport/request state drains. */
int32_t gm_page_load(page_slice path, page_slice identity, int64_t schema) {
    if (path.len <= 0 || path.len > 4096 || identity.len != 64 ||
        memchr(path.data, 0, (size_t)path.len)) return -1;
    char filename[4097]; memcpy(filename, path.data, (size_t)path.len); filename[path.len] = 0;
    for (int32_t i = 0; i < page_count; i++) {
        PageImage *p = &page_images[i];
        if (!strcmp(p->path, filename))
            return !memcmp(p->identity, identity.data, 64) && p->schema == schema ? i + 1 : -1;
    }
    PageImage candidate = {0}; candidate.library = dlopen(filename, RTLD_NOW | RTLD_LOCAL);
    if (!candidate.library) return -2;
#define PAGE_SYMBOL(field, name) do { *(void **)(&candidate.field) = dlsym(candidate.library, name); if (!candidate.field) goto reject; } while (0)
    PAGE_SYMBOL(init, "goose_init"); PAGE_SYMBOL(stop, "goose_exit");
    PAGE_SYMBOL(abi, "route_abi"); PAGE_SYMBOL(schema_fn, "route_schema");
    PAGE_SYMBOL(identity_fn, "route_identity"); PAGE_SYMBOL(prepare, "route_prepare");
    PAGE_SYMBOL(bytes, "route_bytes");
#undef PAGE_SYMBOL
    candidate.init(0, NULL);
    int64_t n = 0; const uint8_t *bytes = candidate.identity_fn(&n);
    if (candidate.abi() != 2 || candidate.schema_fn() != schema || n != 64 ||
        !bytes || memcmp(bytes, identity.data, 64)) { candidate.stop(); goto reject; }
    if (page_count == PAGE_CAP) {
        // All ABI2 calls complete synchronously; no async state/borrowed bytes
        // escape. Stop the temporary candidate first, then the previous tail,
        // then initialize the replacement atop the still-live handler chain.
        candidate.stop(); PageImage *tail = &page_images[--page_count];
        tail->stop(); dlclose(tail->library); memset(tail, 0, sizeof(*tail));
        candidate.init(0, NULL);
    }
    memcpy(candidate.path, filename, (size_t)path.len + 1);
    memcpy(candidate.identity, identity.data, 64); candidate.schema = schema;
    page_images[page_count++] = candidate;
    if (!page_exit_registered) { atexit(gm_page_shutdown); page_exit_registered = true; }
    return page_count;
reject:
    dlclose(candidate.library); return -3;
}
bool gm_page_prepare(int32_t slot, page_slice target) {
    if (slot <= 0 || slot > page_count || target.len < 0 || target.len > 8192) return false;
    return page_images[slot - 1].prepare(target.data, target.len);
}
bool gm_page_bytes(int32_t slot, int32_t operation, gs_rref out) {
    if (slot <= 0 || slot > page_count) return false;
    int64_t n = 0; const uint8_t *bytes = page_images[slot - 1].bytes(operation, &n);
    if (n < 0 || n > PAGE_BYTES || (n && !bytes)) return false;
    if (n) gs_bld_append(out, bytes, (size_t)n);
    return true;
}
