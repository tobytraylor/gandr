#ifndef GANDR_TRANSPORT_CONTEXT_H
#define GANDR_TRANSPORT_CONTEXT_H
#include <stdint.h>
#include <stdbool.h>

/* C host ownership API. Goose's existing r_* facade uses the context bound
 * to its worker thread. Binding never transfers an active context to a thread.
 * Objects returned here are C-owned; no borrowed Goose storage is retained. */
typedef struct GandrTransport GandrTransport;
enum { R_CONTEXT_SHARED_PROVIDERS = 1u, R_CONTEXT_BROTLI = 2u };

/* features=0 gives an independent identity-encoding transport. BROTLI adds
 * per-owner loader references, encoder state and budgets. Exactly one started
 * context may use SHARED_PROVIDERS (gzip and optional auth/SQLite). Legacy r_start creates
 * that full-feature context automatically. A second lease fails with UV_EBUSY. */
GandrTransport *r_context_create(uint32_t features);
/* NULL unbinds an explicit context. Finish an implicit legacy context before
 * switching away: no external owner exists to reclaim that implicit object. */
int32_t r_context_bind(GandrTransport *context); /* Owner thread only. */
int32_t r_context_is_current(void *context);
int32_t r_context_stop(GandrTransport *context); /* Stop admission and cancel/drain. */
/* Call r_next until 0, then r_finish before destroy. Never frees a live loop. */
int32_t r_context_destroy(GandrTransport *context);
/* Pointer-free lifecycle for a Goose worker. Identity or opt-in Brotli, finite
 * connection/deadline/auxiliary limits. Features are 0 or BROTLI.
 * Stop, pump until 0, then r_finish frees it. */
int32_t r_owner_start(int32_t port, int32_t capacity, int64_t deadline_ms, int32_t work_limit, int32_t features);
int32_t r_owner_stop(void);

/* Caller-owned Goose compression negotiation. C applies status/MIME/size and
 * existing small-response policy. Supported bits:1 caller gzip,2 native Brotli,
 * 4 caller zlib/HTTP deflate; identity is implicit. Brotli requires a context
 * codec and must use r_reply_type, not r_reply_encoded. Returns -2 for invalid metadata and -1 when no
 * representation is acceptable. */
int32_t r_response_encoding(int64_t id, int32_t status, int32_t mime,
                            int64_t raw_len, int32_t supported);
#endif
