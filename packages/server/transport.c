/* libuv capability layer. All callbacks run on one loop thread except work_cb.
   No Goose pointer survives an FFI call. IDs are monotonic, never raw pointers.
   Deliberately bounded HTTP/1 GET transport; see server-architecture.md. */
#define _GNU_SOURCE
#include "goose.h"
#include <uv.h>
#include <stdint.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <signal.h>
#include <errno.h>
#include <inttypes.h>
#include <limits.h>
#include <stdatomic.h>
#include "native/transport_context.h"
#include "native/worker_group.h"

/* Pinned, stateless HTTP/1 parser. headers() below remains the
 * policy gate for CRLF, field names, duplicate framing fields and limits. */
#include "third_party/picohttpparser/picohttpparser.h"
#include "third_party/picohttpparser/picohttpparser.c"
#include "native/compression.h"
#include "native/gzip.h"
#include "native/encoding.h"

#define SLOTS 8192
#define HEADER_LIMIT 8192
#define RPC_BODY_LIMIT 384
#define RPC_LEGACY_BODY_LIMIT 256
#define AUTH_BODY_LIMIT 1024
#define REQUEST_INPUT_CAPACITY (HEADER_LIMIT + AUTH_BODY_LIMIT + 1)
#define REQUEST_INPUT_POOL_LIMIT 8
#define BODY_LIMIT 262144
#define WASM_ASSET_LIMIT (1024 * 1024)
// Highlighted Source pages can exceed1MiB. Keep a finite document bound while
// permitting the website's complete source closure to be prerendered.
#define HTML_DOCUMENT_LIMIT (4 * 1024 * 1024)
#define SCRIPT_ASSET_LIMIT (2 * 1024 * 1024)
#define OP_LIMIT 8192
// Async components can fan out several requests plus their deadline timer.
#define OPS_PER_CONNECTION 32
#define EVENT_LIMIT 32768
#define BYTE_LIMIT (16 * 1024 * 1024)
#define IDLE_CONNECTION_MS 10000
// One copied write per stream. The producer retains at most its next packet.
#define STREAM_CHUNK_LIMIT 16384
typedef struct { const uint8_t *data; int64_t len; } Bytes;
typedef struct Conn Conn;
typedef struct Op Op;
typedef struct { int kind, gzip; GandrCodec *brotli; } ResponseCodec;
typedef struct Event {
    struct Event *next;
    int kind, token, status;
    int64_t id;
    size_t len;
    char data[];
} Event;
struct Conn {
    uv_tcp_t tcp;
    GandrTransport *context;
    uv_timer_t deadline;
    uv_write_t write;
    uv_shutdown_t shutdown;
    int refs, closing, dispatched, replying, policy_pending, group_reserved;
    int http11, keep_alive, streaming, stream_busy, stream_ending;
    int64_t id;
    size_t used, output_len;
    char *input;
    int rpc, auth, no_store;
    char method[8];
    size_t body_start, body_len, path_start, path_len;
    char *output;
    GandrEncoding encodings;
    ResponseCodec *codec;
    Conn *write_next;
    uv_write_cb immediate_write;
    Op *ops[OPS_PER_CONNECTION];
};
enum { TIMER = 1, GET = 2, WORK = 3 };
struct Op {
    uv_tcp_t tcp;
    GandrTransport *context;
    uv_timer_t timer;
    uv_connect_t connect;
    uv_write_t write;
    uv_work_t work;
    int type, token, closing, refs, tcp_on, timer_on, scope;
    int64_t owner;
    uint64_t delay;
    char *data;
    size_t len;
    char request[512];
};
struct GandrTransport {
    uv_thread_t owner_thread;
    uint32_t features, next_slot, group_index;
    GandrWorkerGroupId group;
    int group_joined;
    int implicit, started, loop_ready, polling, auth_attached, db_attached;
    GandrCodecOwner brotli;
    uv_loop_t loop;
    uv_tcp_t listener;
    uv_signal_t term, intr;
    uv_fs_event_t dev_changes[2];
    int dev_watch_count, dev_watch_state, dev_watch_pending, dev_inputs_changed;
    int64_t dev_watch_cursor;
    Conn **slots; /* Sized once from the configured owner quota. */
    Event *head, *tail, *current;
    Conn *write_head, *write_tail;
    int capacity, stopping, active, peak, ops, work, work_peak, work_limit;
    int port;
    int events, event_peak;
    int events_since_poll;
    int64_t deadline_ms, accepted, completed, rejected, timed_out, idle_timed_out, cancelled, dropped;
    size_t event_bytes, output_bytes;
    char *input_pool[REQUEST_INPUT_POOL_LIMIT];
    size_t input_pool_count, input_pool_bytes, input_live;
    uint64_t input_allocations, input_reuses;
    uint64_t try_write_bytes, copied_write_bytes, try_write_full, try_write_partial, try_write_blocked;
};
/* Only the compatibility binding is thread-local. Callback ownership always
 * comes from Conn/Op/handle data, even when another context is bound. */
static _Thread_local GandrTransport *current_transport;
static _Atomic(GandrTransport *) shared_provider_owner;
static _Atomic uint64_t next_request_id;
static void free_input_pool(GandrTransport *ctx) {
    for (size_t i = 0; i < ctx->input_pool_count; i++) free(ctx->input_pool[i]);
    ctx->input_pool_count = 0;
    ctx->input_pool_bytes = 0;
}
static void return_conn_input(Conn *c) {
    GandrTransport *ctx = c->context;
    if (!c->input) return;
    ctx->input_live--;
    if (ctx->input_pool_count < REQUEST_INPUT_POOL_LIMIT &&
        ctx->input_pool_count < (size_t)ctx->capacity) {
        ctx->input_pool[ctx->input_pool_count++] = c->input;
        ctx->input_pool_bytes += REQUEST_INPUT_CAPACITY;
    } else free(c->input);
    c->input = NULL;
}
static int on_context_thread(const GandrTransport *ctx) {
    uv_thread_t thread = uv_thread_self();
    return ctx && uv_thread_equal(&ctx->owner_thread, &thread);
}
static GandrTransport *bound_transport(void) {
    return current_transport && current_transport->started ? current_transport : NULL;
}
GandrTransport *r_context_create(uint32_t features) {
    if (features & ~(R_CONTEXT_SHARED_PROVIDERS | R_CONTEXT_BROTLI)) return NULL;
    GandrTransport *ctx = calloc(1, sizeof *ctx);
    if (ctx) { ctx->owner_thread = uv_thread_self(); ctx->features = features; gandr_codec_owner_init(&ctx->brotli); }
    return ctx;
}
int32_t r_context_bind(GandrTransport *ctx) {
    if (ctx && !on_context_thread(ctx)) return UV_EPERM;
    if (current_transport && (current_transport->polling ||
        (current_transport->implicit && current_transport->started && ctx != current_transport))) return UV_EBUSY;
    current_transport = ctx; return 0;
}
int32_t r_context_is_current(void *context) {
    return context && current_transport == context && on_context_thread(context);
}
int32_t r_context_destroy(GandrTransport *ctx) {
    if (!on_context_thread(ctx)) return UV_EPERM;
    if (ctx->started || ctx->loop_ready || ctx->write_head || ctx->auth_attached || ctx->db_attached ||
        ctx->ops || ctx->active || ctx->input_live) return UV_EBUSY;
    if (!gandr_codec_owner_release(&ctx->brotli)) return UV_EBUSY;
    if (current_transport == ctx) current_transport = NULL;
    free_input_pool(ctx); free(ctx->slots); free(ctx); return 0;
}

static int compressible(int mime) {
    return mime == 0 || mime == 1 || mime == 2 || mime == 3 ||
        mime == 4 || mime == 6 || mime == 9 || mime == 13;
}
static void response_codec_close(ResponseCodec *codec) {
    if (!codec) return;
    if (codec->kind == GANDR_GZIP || codec->kind == GANDR_DEFLATE) gandr_gzip_close(codec->gzip);
    else gandr_codec_close(codec->brotli);
    free(codec);
}
static ResponseCodec *response_codec_open(GandrTransport *ctx, int kind) {
    ResponseCodec *codec = calloc(1, sizeof *codec);
    if (!codec) return NULL;
    codec->kind = kind;
    if (kind == GANDR_GZIP || kind == GANDR_DEFLATE) {
        codec->gzip = gandr_gzip_open(kind == GANDR_DEFLATE ? 1 : 0);
        if (codec->gzip >= 0) return codec;
    } else if (kind == GANDR_BROTLI) {
        codec->brotli = gandr_codec_open(&ctx->brotli, kind);
        if (codec->brotli) return codec;
    }
    free(codec); return NULL;
}
static int response_codec_write(ResponseCodec *codec, const unsigned char *input,
        size_t size, int finish, unsigned char *out, size_t capacity, size_t *written) {
    if (codec->kind == GANDR_GZIP || codec->kind == GANDR_DEFLATE)
        return gandr_gzip_write(codec->gzip, input, size, finish, out, capacity, written);
    return gandr_codec_write(codec->brotli, input, size, finish, out, capacity, written);
}
static Conn *lookup(GandrTransport *ctx, int64_t id);
static size_t response_limit(int mime);
static int request_field(const char *data, size_t head, const char *name, const char **value, size_t *size);
static int response_encoding(Conn *c, int eligible) {
    if (!eligible || !c->encodings.present)
        return gandr_encoding_select(&c->encodings, 0, 0, 0);
    int shared = (c->context->features & R_CONTEXT_SHARED_PROVIDERS) != 0;
    int brotli = (c->context->features & (R_CONTEXT_SHARED_PROVIDERS | R_CONTEXT_BROTLI)) != 0;
    return gandr_encoding_select(&c->encodings, eligible,
        shared && (c->encodings.q[1] > 0 || c->encodings.q[3] > 0) && gandr_gzip_available(),
        brotli && c->encodings.q[2] > 0 && gandr_codec_available(&c->context->brotli, GANDR_BROTLI));
}

/* Caller-owned gzip/zlib streams need no exported Goose provider image.
 * Brotli, when offered, remains on the context-owned native codec path. */
static int response_encoding_supported(Conn *c, int eligible, int supported) {
    if (!eligible || !c->encodings.present)
        return gandr_encoding_select(&c->encodings, 0, 0, 0);
    int best = c->encodings.q[0], selected = best > 0 ? GANDR_IDENTITY : -1;
    if ((supported & 4) && c->encodings.q[3] > 0 && c->encodings.q[3] >= best) {
        best = c->encodings.q[3]; selected = GANDR_DEFLATE;
    }
    if ((supported & 1) && c->encodings.q[1] > 0 && c->encodings.q[1] >= best) {
        best = c->encodings.q[1]; selected = GANDR_GZIP;
    }
    if ((supported & 2) && c->encodings.q[2] > 0 && c->encodings.q[2] >= best &&
        (c->context->features & (R_CONTEXT_SHARED_PROVIDERS | R_CONTEXT_BROTLI)) &&
        gandr_codec_available(&c->context->brotli, GANDR_BROTLI)) selected = GANDR_BROTLI;
    return selected;
}

int32_t r_response_encoding(int64_t id, int32_t status, int32_t mime,
                            int64_t raw_len, int32_t supported) {
    GandrTransport *ctx = bound_transport();
    Conn *c = lookup(ctx, id);
    if (!c || !c->dispatched || c->replying || c->streaming ||
        status < 100 || status > 599 || mime < 0 || mime > 13 || raw_len < 0 ||
        (uint64_t)raw_len > response_limit(mime) || (uint64_t)raw_len > BYTE_LIMIT ||
        supported < 0 || supported > 7)
        return -2;
    int eligible = status == 200 && !c->auth && !c->rpc && compressible(mime);
    if (status != 200 || (raw_len < 256 && c->encodings.q[0] > 0)) return GANDR_IDENTITY;
    return response_encoding_supported(c, eligible, supported);
}

static const char *response_coding(int encoding) {
    return encoding == GANDR_GZIP ? "Content-Encoding: gzip\r\n" :
        encoding == GANDR_DEFLATE ? "Content-Encoding: deflate\r\n" :
        encoding == GANDR_BROTLI ? "Content-Encoding: br\r\n" : "";
}

/* Optional singleton providers are leased by the full-feature context. */
extern void auth_password_use_loop(uv_loop_t *) __attribute__((weak));
extern void db_async_use_loop(uv_loop_t *) __attribute__((weak));
extern int auth_password_bind_context(uv_loop_t *, void (*)(void *), void *) __attribute__((weak));
extern int auth_password_release_context(uv_loop_t *, void *) __attribute__((weak));
extern int db_async_bind_context(uv_loop_t *, void (*)(void *), void *) __attribute__((weak));
extern int db_async_release_context(uv_loop_t *, void *) __attribute__((weak));
static void context_wake(void *context);
bool r_auth_attach(void) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) return false;
    if (!auth_password_bind_context) return auth_password_use_loop == NULL;
    if (!(ctx->features & R_CONTEXT_SHARED_PROVIDERS) ||
        !auth_password_bind_context(&ctx->loop, context_wake, ctx)) return false;
    ctx->auth_attached = 1; return true;
}
bool r_db_attach(void) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) return false;
    if (!db_async_bind_context) return db_async_use_loop == NULL;
    if (!(ctx->features & R_CONTEXT_SHARED_PROVIDERS) ||
        !db_async_bind_context(&ctx->loop, context_wake, ctx)) return false;
    ctx->db_attached = 1; return true;
}

static void close_conn(Conn *c);
static void close_op(Op *op);
static int respond(Conn *c, int status, const char *body, size_t len);
static Conn *lookup(GandrTransport *ctx, int64_t id) {
    if (!ctx || !ctx->slots || id <= 0 || (uint64_t)id % SLOTS >= (uint32_t)ctx->capacity) return NULL;
    Conn *c = ctx->slots[(uint64_t)id % SLOTS];
    return c && c->id == id && !c->closing ? c : NULL;
}
static int emit(GandrTransport *ctx, int kind, int64_t id, int token, int status, const char *data, size_t len) {
    if (!ctx) return 0;
    if (len > BODY_LIMIT || ctx->events >= EVENT_LIMIT || ctx->event_bytes + len > BYTE_LIMIT) {
        ctx->dropped++; return 0;
    }
    Event *e = malloc(sizeof *e + len);
    if (!e) { ctx->dropped++; return 0; }
    *e = (Event){ .kind = kind, .id = id, .token = token, .status = status, .len = len };
    if (len) memcpy(e->data, data, len);
    if (ctx->tail) ctx->tail->next = e; else ctx->head = e;
    ctx->tail = e;
    ctx->events++;
    ctx->event_bytes += len;
    if (ctx->events > ctx->event_peak) ctx->event_peak = ctx->events;
    return 1;
}
static void context_wake(void *context) {
    GandrTransport *ctx = context;
    if (on_context_thread(ctx) && ctx->started) emit(ctx, 4, 0, 0, 0, NULL, 0);
}
/* A worker completion wakes the Goose reactor even when no socket event is
 * pending. The auth provider consumes this as a service opportunity (kind 4). */
void r_host_wake(void) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return; } emit(ctx, 4, 0, 0, 0, NULL, 0); }
void r_auth_wake(void) { r_host_wake(); }
bool r_host_complete(int64_t id,int32_t tag,int32_t status,Bytes body) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    Conn *c = lookup(ctx, id);
    if (!c || !c->dispatched || c->replying || tag<=0 || status<100 || status>599 || body.len<0 || body.len>4096 || (body.len && !body.data)) return false;
    return emit(ctx, 2,id,tag,status,(const char *)body.data,(size_t)body.len)!=0;
}
static void detach_op(Op *op) {
    GandrTransport *ctx = op->context;
    Conn *c = lookup(ctx, op->owner);
    if (c) for (int i = 0; i < OPS_PER_CONNECTION; i++) if (c->ops[i] == op) c->ops[i] = NULL;
}
static void op_freed(uv_handle_t *h) {
    GandrTransport *ctx = ((Op *)h->data)->context;
    Op *op = h->data;
    if (--op->refs == 0) { free(op->data); free(op); ctx->ops--; }
}
static void close_op(Op *op) {
    GandrTransport *ctx = op->context;
    if (op->closing) return;
    detach_op(op);
    op->closing = 1;
    op->owner = 0;
    if (op->type == WORK) {
        // Running work cannot be forcibly interrupted; its storage lives until after_work.
        uv_cancel((uv_req_t *)&op->work);
        return;
    }
    if (op->tcp_on) { uv_read_stop((uv_stream_t *)&op->tcp); uv_close((uv_handle_t *)&op->tcp, op_freed); }
    if (op->timer_on) { uv_timer_stop(&op->timer); uv_close((uv_handle_t *)&op->timer, op_freed); }
    if (!op->refs) { free(op->data); free(op); ctx->ops--; }
}
static void finish_op(Op *op, int status, const char *body, size_t len) {
    GandrTransport *ctx = op->context;
    Conn *c = lookup(ctx, op->owner);
    if (!op->closing && c && !c->replying && !emit(ctx, 2, op->owner, op->token, status, body, len)) close_conn(c);
    close_op(op);
}
static void release_conn(Conn *c) {
    GandrTransport *ctx = c->context;
    if (--c->refs == 0) {
        ctx->output_bytes -= c->output_len;
        if (c->group_reserved) (void)gandr_worker_group_release(ctx->group, ctx->group_index);
        free(c->output);
        return_conn_input(c);
        free(c);
    }
}
static void conn_freed(uv_handle_t *h) { release_conn(h->data); }
static void cancel_tasks(Conn *c) {
    GandrTransport *ctx = c->context;
    for (int i = 0; i < OPS_PER_CONNECTION; i++) {
        Op *op = c->ops[i];
        c->ops[i] = NULL;
        if (op) { ctx->cancelled++; close_op(op); }
    }
}
static void close_conn(Conn *c) {
    GandrTransport *ctx = c->context;
    if (c->closing) return;
    cancel_tasks(c);
    c->closing = 1;
    response_codec_close(c->codec); c->codec = NULL;
    ctx->slots[(uint64_t)c->id % SLOTS] = NULL;
    ctx->active--;
    emit(ctx, 3, c->id, 0, 0, NULL, 0);
    uv_read_stop((uv_stream_t *)&c->tcp);
    uv_timer_stop(&c->deadline);
    uv_close((uv_handle_t *)&c->tcp, conn_freed);
    uv_close((uv_handle_t *)&c->deadline, conn_freed);
}
static void client_read(uv_stream_t *stream, ssize_t nread, const uv_buf_t *buf);
static void alloc_read(uv_handle_t *h, size_t suggested, uv_buf_t *buf);
static void alloc_conn_read(uv_handle_t *h, size_t suggested, uv_buf_t *buf);
static void idle_deadline(uv_timer_t *t);
static int64_t fresh_connection_id(uint32_t slot) {
    uint64_t previous = atomic_load(&next_request_id), id;
    do {
        id = previous + 1;
        id += (slot + SLOTS - id % SLOTS) % SLOTS;
        if (id > INT64_MAX || id <= previous) return 0;
    } while (!atomic_compare_exchange_weak(&next_request_id, &previous, id));
    return (int64_t)id;
}
static const char *connection_header(const Conn *c) {
    return c->keep_alive && c->dispatched && !c->streaming ?
        "Connection: keep-alive\r\n" : "Connection: close\r\n";
}
static int rearm_connection(Conn *c) {
    GandrTransport *ctx = c->context;
    int64_t old = c->id;
    uint32_t slot = (uint32_t)((uint64_t)old % SLOTS);
    if (!emit(ctx, 3, old, 0, 0, NULL, 0)) return 0;
    ctx->slots[slot] = NULL;
    if (c->output) {
        ctx->output_bytes -= c->output_len;
        free(c->output); c->output = NULL; c->output_len = 0;
    }
    response_codec_close(c->codec); c->codec = NULL;
    return_conn_input(c);
    int64_t id = fresh_connection_id(slot);
    if (!id) return 0;
    c->id = id; ctx->slots[slot] = c;
    c->used = c->body_start = c->body_len = c->path_start = c->path_len = 0;
    c->dispatched = c->replying = c->policy_pending = c->http11 = c->keep_alive = 0;
    c->rpc = c->auth = c->no_store = 0;
    c->streaming = c->stream_busy = c->stream_ending = 0;
    c->method[0] = 0; gandr_encoding_init(&c->encodings);
    uv_timer_stop(&c->deadline);
    if (uv_timer_start(&c->deadline, idle_deadline, IDLE_CONNECTION_MS, 0)) return 0;
    return uv_read_start((uv_stream_t *)&c->tcp, alloc_conn_read, client_read) == 0;
}
static void drain_deadline(uv_timer_t *t) { close_conn(t->data); }
static void shut_down(uv_shutdown_t *shutdown, int status) {
    Conn *c = shutdown->data;
    if (c->closing) return;
    if (status < 0) { close_conn(c); return; }
    uv_timer_start(&c->deadline, drain_deadline, 100, 0);
}
static void written(uv_write_t *w, int status) {
    Conn *c = w->data;
    if (c->closing) return;
    if (status < 0) { close_conn(c); return; }
    if (c->keep_alive && c->dispatched && !c->streaming) {
        if (rearm_connection(c)) return;
        close_conn(c); return;
    }
    if (c->output) {
        c->context->output_bytes -= c->output_len;
        free(c->output); c->output = NULL; c->output_len = 0;
    }
    // Send FIN, then drain unread input briefly. Closing a rejected request with
    // unread bytes immediately can reset TCP and hide the HTTP error response.
    if (uv_read_start((uv_stream_t *)&c->tcp, alloc_conn_read, client_read)) { close_conn(c); return; }
    c->shutdown.data = c;
    if (uv_shutdown(&c->shutdown, (uv_stream_t *)&c->tcp, shut_down)) close_conn(c);
}
static void stream_written(uv_write_t *w, int status) {
    GandrTransport *ctx = ((Conn *)w->data)->context;
    Conn *c = w->data;
    ctx->output_bytes -= c->output_len;
    free(c->output); c->output = NULL; c->output_len = 0;
    c->stream_busy = 0;
    if (c->closing) return;
    if (status < 0) { close_conn(c); return; }
    if (c->stream_ending) { written(w, status); return; }
    // A drain is a producer wakeup, not a task completion. IDs remain monotonic.
    if (!emit(ctx, 5, c->id, 0, 0, NULL, 0)) close_conn(c);
}

/* Borrow at most three spans for one immediate gathered write. Only the unsent
 * suffix may survive this call, in transport-owned storage. Full sends retain
 * the Conn (not the spans) until r_next runs the usual completion callback. */
static int gathered_write(Conn *c, const uv_buf_t *spans, unsigned count, uv_write_cb callback) {
    GandrTransport *ctx = c->context;
    size_t size = 0;
    if (count == 0 || count > 3 || c->immediate_write || c->output || c->output_len) return -1;
    for (unsigned i = 0; i < count; ++i) {
        if (spans[i].len > BYTE_LIMIT - size || (spans[i].len && !spans[i].base)) return -1;
        size += spans[i].len;
    }
    // Reserve fallback headroom before exposing a partial response to the peer.
    if (!size || ctx->output_bytes > BYTE_LIMIT - size) return -1;
    int wrote = uv_try_write((uv_stream_t *)&c->tcp, spans, count);
    if (wrote < 0 && wrote != UV_EAGAIN && wrote != UV_ENOSYS) { close_conn(c); return -1; }
    size_t sent = wrote > 0 ? (size_t)wrote : 0;
    if (sent > size) { close_conn(c); return -1; }
    ctx->try_write_bytes += sent;
    c->write.data = c;
    if (sent == size) {
        // No payload reservation; partial sends below account only their suffix.
        ctx->try_write_full++;
        c->refs++; c->immediate_write = callback; c->write_next = NULL;
        if (ctx->write_tail) ctx->write_tail->write_next = c; else ctx->write_head = c;
        ctx->write_tail = c;
        return 1;
    }
    if (sent) ctx->try_write_partial++; else ctx->try_write_blocked++;
    size_t remaining = size - sent;
    char *copy = malloc(remaining);
    if (!copy) { close_conn(c); return -1; }
    size_t skip = sent, at = 0;
    for (unsigned i = 0; i < count; ++i) {
        if (skip >= spans[i].len) { skip -= spans[i].len; continue; }
        size_t take = spans[i].len - skip;
        memcpy(copy + at, spans[i].base + skip, take); at += take; skip = 0;
    }
    c->output = copy; c->output_len = remaining; ctx->output_bytes += remaining;
    ctx->copied_write_bytes += remaining;
    uv_buf_t retained = uv_buf_init(copy, (unsigned int)remaining);
    if (uv_write(&c->write, (uv_stream_t *)&c->tcp, &retained, 1, callback)) {
        ctx->output_bytes -= remaining; free(copy); c->output = NULL; c->output_len = 0;
        close_conn(c); return -1;
    }
    return 1;
}
static int stream_submit(Conn *c, const char *prefix, size_t prefix_len,
                         const char *body, size_t body_len, const char *suffix, size_t suffix_len) {
    if (prefix_len > BYTE_LIMIT || body_len > BYTE_LIMIT || suffix_len > BYTE_LIMIT) return -1;
    uv_buf_t spans[] = {
        uv_buf_init((char *)prefix, (unsigned int)prefix_len),
        uv_buf_init((char *)body, (unsigned int)body_len),
        uv_buf_init((char *)suffix, (unsigned int)suffix_len)
    };
    c->stream_busy = 1;
    int result = gathered_write(c, spans, 3, stream_written);
    if (result < 0) c->stream_busy = 0;
    return result;
}
// Return 1 on acceptance, 0 only when this connection's write must drain,
// and -1 on invalid input/admission failure. No Goose pointer is retained.
int32_t r_stream_begin(int64_t id, int32_t status, int32_t mime) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return -1; }
    Conn *c = lookup(ctx, id);
    if (!c || !c->dispatched || c->replying || c->streaming || !c->http11 ||
        c->rpc || c->auth || status != 200 || (mime != 0 && mime != 1 && mime != 5)) return -1;
    // Streaming remains close-only; do not rearm after its terminal chunk.
    c->keep_alive = 0;
    int encoding = response_encoding(c, mime != 5);
    if (encoding < 0) { respond(c, 406, "no acceptable encoding", 22); return -1; }
    if (encoding && !(c->codec = response_codec_open(ctx, encoding))) {
        if (c->encodings.q[0] <= 0) { respond(c, 503, "encoder capacity", 16); return -1; }
        encoding = 0;
    }
    char head[512];
    int n = snprintf(head, sizeof head,
        "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\nContent-Type: %s\r\n"
        "Cache-Control: no-store\r\nConnection: close\r\n%s%s\r\n",
        mime == 5 ? "application/octet-stream" : mime == 1 ? "text/html; charset=utf-8" : "text/plain; charset=utf-8",
        mime != 5 ? "Vary: Accept-Encoding\r\n" : "", response_coding(encoding));
    if (n < 0 || (size_t)n >= sizeof head) {
        response_codec_close(c->codec); c->codec = NULL; return -1;
    }
    c->streaming = 1;
    int result = stream_submit(c, head, (size_t)n, NULL, 0, NULL, 0);
    if (result < 0 && !c->closing) c->streaming = 0;
    return result;
}
int32_t r_stream_write(int64_t id, Bytes body) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return -1; }
    Conn *c = lookup(ctx, id);
    if (!c || !c->streaming || c->replying || c->stream_ending || body.len <= 0 ||
        body.len > STREAM_CHUNK_LIMIT || !body.data) return -1;
    if (c->stream_busy) return 0;
    unsigned char encoded[65536]; size_t length = (size_t)body.len;
    const char *data = (const char *)body.data;
    if (c->codec) {
        if (!response_codec_write(c->codec, body.data, length, 0, encoded, sizeof encoded, &length)) {
            close_conn(c); return -1;
        }
        data = (const char *)encoded;
        if (!length) { close_conn(c); return -1; }
    }
    char prefix[24]; int n = snprintf(prefix, sizeof prefix, "%zx\r\n", length);
    return stream_submit(c, prefix, (size_t)n, data, length, "\r\n", 2);
}
int32_t r_stream_end(int64_t id) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return -1; }
    Conn *c = lookup(ctx, id);
    if (!c || !c->streaming || c->replying || c->stream_ending) return -1;
    if (c->stream_busy) return 0;
    int result;
    if (c->codec) {
        unsigned char encoded[65536]; size_t length = 0;
        if (!response_codec_write(c->codec, NULL, 0, 1, encoded, sizeof encoded, &length)) {
            close_conn(c); return -1;
        }
        response_codec_close(c->codec); c->codec = NULL;
        if (length) {
            char prefix[24]; int n = snprintf(prefix, sizeof prefix, "%zx\r\n", length);
            result = stream_submit(c, prefix, (size_t)n, (const char *)encoded, length, "\r\n0\r\n\r\n", 7);
        } else result = stream_submit(c, "0\r\n\r\n", 5, NULL, 0, NULL, 0);
    } else result = stream_submit(c, "0\r\n\r\n", 5, NULL, 0, NULL, 0);
    if (result > 0) { c->stream_ending = 1; c->replying = 1; cancel_tasks(c); ctx->completed++; }
    return result;
}
bool r_stream_abort(int64_t id) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    Conn *c = lookup(ctx, id); if (!c || !c->streaming) return false;
    close_conn(c); return true;
}
static size_t response_limit(int mime) {
    return (mime == 3 || mime == 7) ? WASM_ASSET_LIMIT : mime == 1 ? HTML_DOCUMENT_LIMIT : mime == 2 ? SCRIPT_ASSET_LIMIT : BODY_LIMIT;
}
static int valid_cookie(const char *cookie) {
    if (!cookie || strncmp(cookie, "gandr_session=", 14)) return 0;
    size_t n = strlen(cookie);
    if (n != 14 && n != 78) return 0;
    if (n == 78) {
        for (size_t i = 14; i < n; i++) {
            unsigned char ch = (unsigned char)cookie[i];
            if (!((ch >= '0' && ch <= '9') || (ch >= 'a' && ch <= 'f') ||
                  (ch >= 'A' && ch <= 'F'))) return 0;
        }
    }
    for (size_t i = 0; i < n; i++) {
        unsigned char ch = (unsigned char)cookie[i];
        if (ch < 0x21 || ch == ';' || ch == '\r' || ch == '\n') return 0;
    }
    return 1;
}
static int submit_response(Conn *c, const char *head, size_t head_len,
                           const char *body, size_t body_len) {
    GandrTransport *ctx = c ? c->context : NULL;
    if (!c || c->closing || c->replying || c->streaming || !head) return 0;
    if (head_len > BYTE_LIMIT || body_len > BYTE_LIMIT - head_len ||
        ctx->output_bytes > BYTE_LIMIT - (head_len + body_len)) {
        close_conn(c); return 0;
    }
    c->replying = 1;
    cancel_tasks(c); uv_read_stop((uv_stream_t *)&c->tcp); c->write.data = c;
    uv_buf_t spans[] = { uv_buf_init((char *)head, (unsigned int)head_len),
                         uv_buf_init((char *)body, (unsigned int)body_len) };
    if (gathered_write(c, spans, 2, written) < 0) {
        close_conn(c); return 0;
    }
    ctx->completed++;
    return 1;
}
static int respond_cookie(Conn *c, int status, const char *body, size_t len, int mime, const char *cookie) {
    GandrTransport *ctx = c ? c->context : NULL;
    if (cookie && !valid_cookie(cookie)) return 0;
    if (!c || c->closing || c->replying || c->streaming || len > response_limit(mime)) return 0;
    if (mime < 0 || mime > 13) return 0;
    int eligible = status == 200 && !c->auth && !c->rpc && !cookie && compressible(mime);
    int encoding = status == 200 && !(len < 256 && c->encodings.q[0] > 0) ? response_encoding(c, eligible) : 0;
    if (encoding < 0) { status = 406; body = "no acceptable encoding"; len = 22; mime = 0; encoding = 0; }
    if (len < 256 && c->encodings.q[0] > 0) encoding = 0;
    unsigned char *encoded = NULL;
    if (encoding) {
        ResponseCodec *codec = response_codec_open(ctx, encoding);
        size_t capacity = len + len / 8 + 65536, used = 0, at = 0;
        if (codec && capacity <= BYTE_LIMIT && ctx->output_bytes <= BYTE_LIMIT - capacity)
            encoded = malloc(capacity);
        int success = encoded != NULL;
        while (success) {
            size_t take = len - at; if (take > STREAM_CHUNK_LIMIT) take = STREAM_CHUNK_LIMIT;
            size_t produced = 0;
            success = response_codec_write(codec, take ? (const unsigned char *)body + at : NULL, take,
                at + take == len, encoded + used, capacity - used, &produced);
            used += produced; at += take;
            if (at == len) break;
        }
        response_codec_close(codec);
        if (!success || (used >= len && c->encodings.q[0] > 0)) {
            free(encoded); encoded = NULL; encoding = 0;
            if (!success && c->encodings.q[0] <= 0) { status = 503; body = "encoder capacity"; len = 16; mime = 0; }
        } else { body = (const char *)encoded; len = used; }
    }
    char head[768];
    static const char *types[] = { "text/plain; charset=utf-8", "text/html; charset=utf-8",
        "text/javascript; charset=utf-8", "application/wasm", "text/css; charset=utf-8",
        "application/octet-stream", "application/json", "image/png", "image/jpeg",
        "image/svg+xml", "image/gif", "image/x-icon", "font/woff2", "application/xml; charset=utf-8" };
    if (mime < 0 || mime > 13) return 0;
    const char *reason = status == 200 ? "OK" : status == 201 ? "Created" : status == 401 ? "Unauthorized" : status == 409 ? "Conflict" : status == 404 ? "Not Found" :
        status == 403 ? "Forbidden" : status == 406 ? "Not Acceptable" : status == 413 ? "Content Too Large" :
        status == 415 ? "Unsupported Media Type" : status == 405 ? "Method Not Allowed" : status == 431 ? "Request Header Fields Too Large" :
        status == 502 ? "Bad Gateway" : status == 503 ? "Service Unavailable" :
        status == 504 ? "Gateway Timeout" : status == 500 ? "Internal Server Error" : "Bad Request";
    const char *cache = c->rpc || c->auth || c->no_store ? "Cache-Control: no-store\r\n" : "";
    const char *vary = c->auth || c->rpc ? "Vary: Cookie, Origin\r\n" : "";
    const char *set = cookie ? "Set-Cookie: " : "";
    const char *suffix = cookie ? (strlen(cookie) == 14 ? "; Max-Age=0; HttpOnly; SameSite=Strict; Path=/\r\n" : "; HttpOnly; SameSite=Strict; Path=/\r\n") : "";
    int n = snprintf(head, sizeof head, "HTTP/1.1 %d %s\r\nContent-Length: %zu\r\n"
        "Content-Type: %s\r\n%s%s%s%s%s%s%s%s\r\n", status, reason, len, types[mime], connection_header(c),
        cache, vary, eligible ? "Vary: Accept-Encoding\r\n" : "", response_coding(encoding),
        set, cookie ? cookie : "", suffix);
    if (n < 0 || (size_t)n >= sizeof head) { free(encoded); return 0; }
    int result = submit_response(c, head, (size_t)n, body, len);
    free(encoded);
    return result;
}
static int respond_as(Conn *c, int status, const char *body, size_t len, int mime) {
    return respond_cookie(c, status, body, len, mime, NULL);
}

/* Complete response handoff for a caller-owned Goose encoder. C validates the
 * negotiated numeric coding and retains only its own copy for libuv. */
static int respond_encoded(Conn *c, int status, const char *body, size_t len,
                           int mime, int encoding, size_t raw_len) {
    if (!c || !c->dispatched || c->closing || c->replying || c->streaming ||
        (!body && len) || mime < 0 || mime > 13 || raw_len > response_limit(mime) ||
        raw_len > BYTE_LIMIT || len > BYTE_LIMIT ||
        (encoding != GANDR_IDENTITY && encoding != GANDR_GZIP && encoding != GANDR_DEFLATE)) return 0;
    if (encoding == GANDR_IDENTITY && len != raw_len) return 0;
    if (encoding != GANDR_IDENTITY && len > raw_len + raw_len / 8 + 65536) return 0;
    int eligible = status == 200 && !c->auth && !c->rpc && compressible(mime);
    int selected = r_response_encoding(c->id, status, mime, (int64_t)raw_len,
        encoding == GANDR_GZIP ? 1 : encoding == GANDR_DEFLATE ? 4 : 0);
    if (selected != encoding) return 0;
    static const char *types[] = { "text/plain; charset=utf-8", "text/html; charset=utf-8",
        "text/javascript; charset=utf-8", "application/wasm", "text/css; charset=utf-8",
        "application/octet-stream", "application/json", "image/png", "image/jpeg",
        "image/svg+xml", "image/gif", "image/x-icon", "font/woff2", "application/xml; charset=utf-8" };
    const char *reason = status == 200 ? "OK" : status == 201 ? "Created" : status == 401 ? "Unauthorized" : status == 409 ? "Conflict" : status == 404 ? "Not Found" :
        status == 403 ? "Forbidden" : status == 406 ? "Not Acceptable" : status == 413 ? "Content Too Large" :
        status == 415 ? "Unsupported Media Type" : status == 405 ? "Method Not Allowed" : status == 431 ? "Request Header Fields Too Large" :
        status == 502 ? "Bad Gateway" : status == 503 ? "Service Unavailable" : status == 504 ? "Gateway Timeout" : status == 500 ? "Internal Server Error" : "Bad Request";
    const char *cache = c->rpc || c->auth || c->no_store ? "Cache-Control: no-store\r\n" : "";
    const char *vary = c->auth || c->rpc ? "Vary: Cookie, Origin\r\n" : "";
    char head[768];
    int n = snprintf(head, sizeof head, "HTTP/1.1 %d %s\r\nContent-Length: %zu\r\n"
        "Content-Type: %s\r\n%s%s%s%s%s\r\n", status, reason, len, types[mime], connection_header(c),
        cache, vary, eligible ? "Vary: Accept-Encoding\r\n" : "", response_coding(encoding));
    if (n < 0 || (size_t)n >= sizeof head) return 0;
    return submit_response(c, head, (size_t)n, body, len);
}

bool r_reply_encoded(int64_t id, int32_t status, int32_t mime, int32_t encoding,
                     int64_t raw_len, Bytes body) {
    GandrTransport *ctx = bound_transport();
    Conn *c = lookup(ctx, id);
    if (!c || body.len < 0 || raw_len < 0 || (body.len && !body.data)) return false;
    return respond_encoded(c, status, (const char *)body.data, (size_t)body.len,
                           mime, encoding, (size_t)raw_len) != 0;
}

/* Build-time complete-response Brotli. No loop, connection or global codec
 * owner is retained. Append only after successful bounded encoding/cleanup.
 * 0: optional encoder absent; 1: appended; -1: invalid input/encoding failure. */
int32_t r_precompress_brotli(Bytes raw, gs_rref out) {
    if (raw.len < 0 || (raw.len && !raw.data) || raw.len > HTML_DOCUMENT_LIMIT) return -1;
    GandrCodecOwner owner; gandr_codec_owner_init(&owner);
    if (!gandr_codec_available(&owner, GANDR_BROTLI)) {
        (void)gandr_codec_owner_release(&owner); return 0;
    }
    GandrCodec *codec = gandr_codec_open(&owner, GANDR_BROTLI);
    size_t capacity = (size_t)raw.len + (size_t)raw.len / 8 + 65536, used = 0;
    unsigned char *encoded = codec ? malloc(capacity) : NULL;
    int success = encoded && gandr_codec_write(codec, raw.data, (size_t)raw.len, 1, encoded, capacity, &used);
    gandr_codec_close(codec);
    success = gandr_codec_owner_release(&owner) && success;
    if (success) gs_bld_append(out, encoded, used);
    free(encoded); return success ? 1 : -1;
}

/* Immutable, validated prerender artifacts. Availability comes from stored
 * bytes, never a live codec/provider. Only borrowed inputs during this call. */
static int cache_hash(Bytes hash) {
    if (!hash.data || hash.len != 64) return 0;
    for (int i = 0; i < 64; ++i)
        if (!((hash.data[i] >= '0' && hash.data[i] <= '9') ||
              (hash.data[i] >= 'a' && hash.data[i] <= 'f'))) return 0;
    return 1;
}
static int cache_matches(const char *value, size_t size, Bytes hash) {
    size_t at = 0; int matched = 0;
    while (at < size && (value[at] == ' ' || value[at] == '\t')) ++at;
    if (at < size && value[at] == '*') {
        ++at; while (at < size && (value[at] == ' ' || value[at] == '\t')) ++at;
        return at == size;
    }
    while (at < size) {
        if (at + 2 < size && value[at] == 'W' && value[at + 1] == '/') at += 2;
        if (value[at++] != '"') return 0;
        size_t start = at;
        while (at < size && value[at] != '"') ++at;
        if (at == size) return 0;
        if (at - start == 64 && !memcmp(value + start, hash.data, 64)) matched = 1;
        ++at; while (at < size && (value[at] == ' ' || value[at] == '\t')) ++at;
        if (at == size) return matched;
        if (value[at++] != ',') return 0;
        while (at < size && (value[at] == ' ' || value[at] == '\t')) ++at;
        if (at == size) return 0;
    }
    return 0;
}
bool r_reply_cached_html(int64_t id, Bytes raw, Bytes gzip, Bytes brotli, Bytes raw_hash, Bytes gzip_hash, Bytes brotli_hash) {
    GandrTransport *ctx = bound_transport(); Conn *c = lookup(ctx, id);
    if (!c || !c->dispatched || c->replying || c->streaming || c->auth || c->rpc || c->no_store ||
        raw.len < 0 || (raw.len && !raw.data) || raw.len > HTML_DOCUMENT_LIMIT || !cache_hash(raw_hash) ||
        gzip.len < 0 || (gzip.len && (!gzip.data || !cache_hash(gzip_hash))) ||
        gzip.len > raw.len + raw.len / 8 + 65536 ||
        brotli.len < 0 || (brotli.len && (!brotli.data || !cache_hash(brotli_hash))) ||
        brotli.len > raw.len + raw.len / 8 + 65536) return false;
    /* Stored availability only: never probe a request-time encoder. Gzip's
     * availability does not imply a stored HTTP-deflate representation. */
    int best = c->encodings.q[0], encoding = best > 0 ? GANDR_IDENTITY : -1;
    if (c->encodings.present && !(raw.len < 256 && best > 0)) {
        if (gzip.len && c->encodings.q[1] > 0 && c->encodings.q[1] >= best) {
            best = c->encodings.q[1]; encoding = GANDR_GZIP;
        }
        if (brotli.len && c->encodings.q[2] > 0 && c->encodings.q[2] >= best) encoding = GANDR_BROTLI;
    }
    Bytes selected = encoding == GANDR_BROTLI ? brotli : encoding == GANDR_GZIP ? gzip : raw;
    if (encoding > 0 && selected.len >= raw.len && c->encodings.q[0] > 0) { encoding = GANDR_IDENTITY; selected = raw; }
    Bytes hash = encoding == GANDR_BROTLI ? brotli_hash : encoding == GANDR_GZIP ? gzip_hash : raw_hash;
    const char *conditional = NULL; size_t conditional_len = 0;
    int unchanged = encoding >= 0 && request_field(c->input, c->body_start,
        "If-None-Match", &conditional, &conditional_len) == 1 && cache_matches(conditional, conditional_len, hash);
    char head[512]; int n;
    if (encoding < 0) {
        n = snprintf(head, sizeof head, "HTTP/1.1 406 Not Acceptable\r\nContent-Length: 22\r\n"
            "Content-Type: text/plain; charset=utf-8\r\nVary: Accept-Encoding\r\n%s\r\n", connection_header(c));
        selected = (Bytes){ .data = (const unsigned char *)"no acceptable encoding", .len = 22 };
    } else if (unchanged) {
        n = snprintf(head, sizeof head, "HTTP/1.1 304 Not Modified\r\nETag: \"%.*s\"\r\n"
            "Cache-Control: no-cache\r\nVary: Accept-Encoding\r\n%s%s\r\n",
            64, (const char *)hash.data, response_coding(encoding), connection_header(c));
        selected.len = 0;
    } else {
        n = snprintf(head, sizeof head, "HTTP/1.1 200 OK\r\nContent-Length: %zu\r\n"
            "Content-Type: text/html; charset=utf-8\r\nETag: \"%.*s\"\r\nCache-Control: no-cache\r\n"
            "Vary: Accept-Encoding\r\n%s%s\r\n",
            (size_t)selected.len, 64, (const char *)hash.data, response_coding(encoding), connection_header(c));
    }
    return n >= 0 && (size_t)n < sizeof head &&
        submit_response(c, head, (size_t)n, (const char *)selected.data, (size_t)selected.len);
}
static int respond(Conn *c, int status, const char *body, size_t len) { return respond_as(c, status, body, len, 0); }
static void idle_deadline(uv_timer_t *t) {
    GandrTransport *ctx = ((Conn *)t->data)->context;
    // Browsers can open speculative sockets before sending a request. There is
    // no HTTP request to answer yet; expire unused admission silently.
    ctx->idle_timed_out++;
    close_conn(t->data);
}
static void deadline(uv_timer_t *t) {
    GandrTransport *ctx = ((Conn *)t->data)->context;
    Conn *c = t->data;
    ctx->timed_out++;
    if (c->replying || c->streaming) { close_conn(c); return; }
    respond(c, 504, "request deadline", 16);
    // Give the small timeout response a bounded opportunity to flush.
    uv_timer_start(&c->deadline, deadline, 100, 0);
}
static void alloc_read(uv_handle_t *h, size_t suggested, uv_buf_t *buf) {
    (void)h; (void)suggested;
    buf->base = malloc(8192); buf->len = buf->base ? 8192 : 0;
}
static void alloc_conn_read(uv_handle_t *h, size_t suggested, uv_buf_t *buf) {
    Conn *c = h->data;
    GandrTransport *ctx = c->context;
    (void)suggested;
    if (!c->input) {
        if (ctx->input_pool_count) {
            c->input = ctx->input_pool[--ctx->input_pool_count];
            ctx->input_pool[ctx->input_pool_count] = NULL;
            ctx->input_pool_bytes -= REQUEST_INPUT_CAPACITY;
            ctx->input_reuses++;
        } else if (ctx->input_live + ctx->input_pool_count < (size_t)ctx->capacity) {
            c->input = malloc(REQUEST_INPUT_CAPACITY);
            if (c->input) ctx->input_allocations++;
        }
        if (c->input) ctx->input_live++;
        else ctx->rejected++; /* Closing connections still consume this quota. */
    }
    size_t used = c->used < REQUEST_INPUT_CAPACITY ? c->used : REQUEST_INPUT_CAPACITY;
    buf->base = c->input ? c->input + used : NULL;
    buf->len = c->input ? REQUEST_INPUT_CAPACITY - used : 0;
}
// A strict subset: no transfer encodings, no folded fields, one decimal Content-Length.
// Returns header length, 0 incomplete, -1 malformed, -2 too large.
static int headers(char *data, size_t len, int64_t *length) {
    if (!len) return 0;
    char *end = memmem(data, len, "\r\n\r\n", 4);
    if (!end) return len >= HEADER_LIMIT ? -2 : 0;
    size_t size = (size_t)(end - data) + 4;
    if (size > HEADER_LIMIT) return -2;
    for (size_t i = 0; i < size; i++) {
        unsigned char ch = data[i];
        if (ch == 0 || ch == 127 || (ch < 32 && ch != '\r' && ch != '\n' && ch != '\t')) return -1;
        if (ch == '\n' && (i == 0 || data[i-1] != '\r')) return -1;
        if (ch == '\r' && (i+1 == size || data[i+1] != '\n')) return -1;
    }
    char *p = memmem(data, size, "\r\n", 2);
    if (!p) return -1;
    p += 2; *length = -1;
    while (p < end) {
        char *line = memmem(p, (size_t)(end + 2 - p), "\r\n", 2);
        if (!line || *p == ' ' || *p == '\t') return -1;
        char *colon = memchr(p, ':', (size_t)(line - p));
        if (!colon || colon == p) return -1;
        for (char *k = p; k < colon; k++) {
            if (!( (*k >= 'a' && *k <= 'z') || (*k >= 'A' && *k <= 'Z') ||
                (*k >= '0' && *k <= '9') || strchr("!#$%&'*+-.^_`|~", *k))) return -1;
        }
        size_t key = (size_t)(colon - p);
        if (key == 17 && !strncasecmp(p, "Transfer-Encoding", key)) return -1;
        if (key == 14 && !strncasecmp(p, "Content-Length", key)) {
            if (*length != -1) return -1;
            char *v = colon + 1;
            while (v < line && (*v == ' ' || *v == '\t')) v++;
            if (v == line || *v < '0' || *v > '9') return -1;
            int64_t n = 0;
            while (v < line && *v >= '0' && *v <= '9') {
                n = n * 10 + *v++ - '0';
                if (n > BODY_LIMIT) return -1;
            }
            while (v < line && (*v == ' ' || *v == '\t')) v++;
            if (v != line) return -1;
            *length = n;
        }
        p = line + 2;
    }
    return (int)size;
}
// Return one trimmed field, rejecting duplicates. headers() already checked syntax.
static int request_field(const char *data, size_t head, const char *name, const char **value, size_t *size) {
    const char *p = memmem(data, head, "\r\n", 2); int found = 0;
    if (!p) return -1;
    p += 2;
    while (p < data + head - 2) {
        const char *end = memmem(p, (size_t)(data + head - p), "\r\n", 2);
        if (!end) return -1;
        const char *colon = memchr(p, ':', (size_t)(end - p));
        if (colon && (size_t)(colon - p) == strlen(name) && !strncasecmp(p, name, strlen(name))) {
            if (found++) return -1;
            const char *v = colon + 1; while (v < end && (*v == ' ' || *v == '\t')) v++;
            const char *last = end; while (last > v && (last[-1] == ' ' || last[-1] == '\t')) last--;
            *value = v; *size = (size_t)(last - v);
        }
        p = end + 2;
    }
    return found;
}
static int connection_token(const char *value, size_t size, const char *token) {
    size_t want = strlen(token), at = 0;
    while (at < size) {
        while (at < size && (value[at] == ' ' || value[at] == '\t' || value[at] == ',')) at++;
        size_t start = at;
        while (at < size && value[at] != ',') at++;
        size_t end = at;
        while (end > start && (value[end - 1] == ' ' || value[end - 1] == '\t')) end--;
        if (end - start == want && !strncasecmp(value + start, token, want)) return 1;
        if (at < size) at++;
    }
    return 0;
}
static int request_preferences(Conn *c, size_t head) {
    gandr_encoding_init(&c->encodings);
    c->keep_alive = 1;
    const char *p = memmem(c->input, head, "\r\n", 2);
    if (!p) return 0;
    p += 2;
    while (p < c->input + head - 2) {
        const char *end = memmem(p, (size_t)(c->input + head - p), "\r\n", 2);
        if (!end) return 0;
        const char *colon = memchr(p, ':', (size_t)(end - p));
        if (colon && colon - p == 15 && !strncasecmp(p, "Accept-Encoding", 15) &&
            !gandr_encoding_add(&c->encodings, colon + 1, (size_t)(end - colon - 1))) return 0;
        // Repeated list fields combine; any close token wins.
        if (colon && colon - p == 10 && !strncasecmp(p, "Connection", 10) &&
            connection_token(colon + 1, (size_t)(end - colon - 1), "close")) c->keep_alive = 0;
        p = end + 2;
    }
    gandr_encoding_finish(&c->encodings); return 1;
}
static void request_body_progress(Conn *c) {
    size_t expected = c->body_start + c->body_len;
    if (c->used > expected) { respond(c, 400, "invalid request framing", 23); return; }
    if (c->used == expected && !c->policy_pending) {
        c->dispatched = 1;
        if (!emit(c->context, 1, c->id, 0, 0, c->input + c->path_start, c->path_len)) close_conn(c);
    }
}
static void client_read(uv_stream_t *stream, ssize_t nread, const uv_buf_t *buf) {
    GandrTransport *ctx = ((Conn *)stream->data)->context;
    Conn *c = stream->data;
    if (nread < 0) { close_conn(c); return; }
    if (nread == 0) { return; }
    if (c->replying) { return; }
    if (c->dispatched) { close_conn(c); return; }
    if (c->used == 0 && uv_timer_start(&c->deadline, deadline, (uint64_t)ctx->deadline_ms, 0)) {
        close_conn(c); return;
    }
    if (!c->input || buf->base != c->input + c->used ||
        c->used + (size_t)nread >= REQUEST_INPUT_CAPACITY) {
        respond(c, 431, "request buffer full", 19); return;
    }
    c->used += (size_t)nread; c->input[c->used] = 0;
    if (c->body_start) { request_body_progress(c); return; }
    int64_t length;
    int head = headers(c->input, c->used, &length);
    if (!head) return;
    if (head < 0) { respond(c, head == -2 ? 431 : 400, "invalid request framing", 23); return; }
    if (!request_preferences(c, (size_t)head)) { respond(c, 400, "invalid Accept-Encoding", 23); return; }
    char method[16], path[2048];
    const char *line = memmem(c->input, (size_t)head, "\r\n", 2);
    if (!line) { respond(c, 400, "invalid request line", 20); return; }
    size_t first_len = (size_t)(line - c->input);
    if (first_len >= 4096) { respond(c, 400, "invalid request line", 20); return; }
    const char *parsed_method = NULL, *parsed_path = NULL;
    size_t parsed_method_len = 0, parsed_path_len = 0, parsed_headers_len = 128;
    int minor_version = -1;
    struct phr_header parsed_headers[128];
    int parsed = phr_parse_request(c->input, (size_t)head,
        &parsed_method, &parsed_method_len, &parsed_path, &parsed_path_len,
        &minor_version, parsed_headers, &parsed_headers_len, 0);
    if (parsed < 0 || parsed != head ||
        parsed_method_len == 0 || parsed_method_len >= sizeof method ||
        parsed_path_len == 0 || parsed_path_len >= sizeof path ||
        minor_version < 0 || minor_version > 1) {
        respond(c, 400, "invalid request line", 20); return;
    }
    memcpy(method, parsed_method, parsed_method_len); method[parsed_method_len] = 0;
    memcpy(path, parsed_path, parsed_path_len); path[parsed_path_len] = 0;
    if (path[0] != '/') { respond(c, 400, "invalid request line", 20); return; }
    c->rpc = !strncmp(path, "/_gsx/rpc/", 10);
    c->http11 = minor_version == 1;
    c->keep_alive = c->http11 && c->keep_alive;
    c->auth = !strncmp(path, "/_gandr/auth/", 13) || !strcmp(path, "/auth-app");
    snprintf(c->method, sizeof c->method, "%s", method);
    int post = !strcmp(method, "POST");
    if ((c->rpc && !post) || (c->auth && !post && strcmp(method, "GET")) ||
        (!c->rpc && !c->auth && strcmp(method, "GET"))) { respond(c, 405, "method not allowed", 18); return; }
    if (c->rpc) {
        if (length < 0) { respond(c, 400, "Content-Length required", 23); return; }
        if (length > (!strncmp(path, "/_gsx/rpc/v5/", 13) ? RPC_BODY_LIMIT : RPC_LEGACY_BODY_LIMIT)) { respond(c, 413, "RPC body too large", 18); return; }
    } else if (c->auth) {
        if (post && (length < 0 || length > AUTH_BODY_LIMIT)) { respond(c, length > AUTH_BODY_LIMIT ? 413 : 400, "auth body invalid", 17); return; }
    } else if (length > 0) { respond(c, 400, "GET body unsupported", 20); return; }
    size_t expected = (size_t)head + (length > 0 ? (size_t)length : 0);
    if (c->used > expected) { respond(c, 400, "invalid request framing", 23); return; }
    c->body_start = (size_t)head; c->body_len = length > 0 ? (size_t)length : 0;
    c->path_start = (size_t)(parsed_path - c->input); c->path_len = parsed_path_len;
    // Check protected headers as soon as they arrive, before waiting for a body.
    // C callbacks only enqueue; they must never call the active Goose image.
    c->policy_pending = c->rpc || c->auth;
    if (c->policy_pending) {
        if (!emit(ctx, 6, c->id, 0, 0, path, strlen(path))) close_conn(c);
    } else { request_body_progress(c); }
    // Continue reading to notice disconnects while application tasks are pending.
}
static void reject_closed(uv_handle_t *h) { free(h); }
/* Prepare handles before descriptor transfer: a false attach leaves fd ownership
 * with the broker. After adoption, every error closes through close_conn(). */
static Conn *prepare_connection(GandrTransport *ctx) {
    if (ctx->stopping || ctx->active >= ctx->capacity) return NULL;
    Conn *c = calloc(1, sizeof *c);
    if (!c) return NULL;
    c->context = ctx; gandr_encoding_init(&c->encodings);
    if (uv_tcp_init(&ctx->loop, &c->tcp)) { free(c); return NULL; }
    c->tcp.data = c; c->refs = 1;
    if (uv_timer_init(&ctx->loop, &c->deadline)) {
        uv_close((uv_handle_t *)&c->tcp, conn_freed); return NULL;
    }
    c->deadline.data = c; c->refs = 2;
    do { ctx->next_slot = (ctx->next_slot + 1) % (uint32_t)ctx->capacity; } while (ctx->slots[ctx->next_slot]);
    c->id = fresh_connection_id(ctx->next_slot);
    if (!c->id) {
        uv_close((uv_handle_t *)&c->tcp, conn_freed);
        uv_close((uv_handle_t *)&c->deadline, conn_freed); return NULL;
    }
    return c;
}
static void abandon_connection(Conn *c) {
    uv_close((uv_handle_t *)&c->tcp, conn_freed);
    uv_close((uv_handle_t *)&c->deadline, conn_freed);
}
static void activate_connection(Conn *c) {
    GandrTransport *ctx = c->context;
    ctx->slots[(uint64_t)c->id % SLOTS] = c;
    ctx->active++; ctx->accepted++;
    if (ctx->active > ctx->peak) ctx->peak = ctx->active;
    if (uv_tcp_nodelay(&c->tcp, 1) ||
        uv_timer_start(&c->deadline, idle_deadline, IDLE_CONNECTION_MS, 0) ||
        uv_read_start((uv_stream_t *)&c->tcp, alloc_conn_read, client_read)) close_conn(c);
}
static bool application_attach(void *context, int fd, uint32_t index) {
    GandrTransport *ctx = context;
    if (!on_context_thread(ctx) || index != ctx->group_index) return false;
    Conn *c = prepare_connection(ctx);
    if (!c) return false;
    if (uv_tcp_open(&c->tcp, fd)) { abandon_connection(c); return false; }
    c->group_reserved = 1;
    activate_connection(c); return true;
}
static void application_stop(void *context, uint32_t index) {
    GandrTransport *ctx = context;
    if (ctx->group_index == index) (void)r_context_stop(ctx);
}
static void connected(uv_stream_t *listener, int status) {
    GandrTransport *ctx = listener->data;
    if (status < 0 || ctx->stopping) return;
    Conn *c = prepare_connection(ctx);
    if (!c) {
        uv_tcp_t *rejected = malloc(sizeof *rejected);
        if (!rejected) return;
        if (uv_tcp_init(&ctx->loop, rejected)) { free(rejected); return; }
        (void)uv_accept(listener, (uv_stream_t *)rejected);
        uv_close((uv_handle_t *)rejected, reject_closed);
        ctx->rejected++; return;
    }
    if (uv_accept(listener, (uv_stream_t *)&c->tcp)) { abandon_connection(c); return; }
    activate_connection(c);
}
static Op *new_op(GandrTransport *ctx, int64_t id, int token, int type) {
    Conn *c = lookup(ctx, id);
    if (!c || c->replying || ctx->ops >= OP_LIMIT) return NULL;
    int slot = 0;
    while (slot < OPS_PER_CONNECTION && c->ops[slot]) slot++;
    if (slot == OPS_PER_CONNECTION) return NULL;
    Op *op = calloc(1, sizeof *op);
    if (!op) return NULL;
    op->context = ctx;
    op->type = type; op->owner = id; op->token = token;
    c->ops[slot] = op; ctx->ops++;
    return op;
}
static void timer_done(uv_timer_t *timer) { finish_op(timer->data, 200, "", 0); }
bool r_timer(int64_t id, int32_t token, int64_t delay_ms) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    if (delay_ms < 0 || delay_ms > 60000) return false;
    Op *op = new_op(ctx, id, token, TIMER);
    if (!op) return false;
    if (uv_timer_init(&ctx->loop, &op->timer)) { close_op(op); return false; }
    op->timer_on = 1; op->refs = 1; op->timer.data = op;
    if (uv_timer_start(&op->timer, timer_done, (uint64_t)delay_ms, 0)) { close_op(op); return false; }
    return true;
}
static void get_read(uv_stream_t *stream, ssize_t nread, const uv_buf_t *buf) {
    Op *op = stream->data;
    if (op->closing) { free(buf->base); return; }
    if (nread > 0) {
        if (op->len + (size_t)nread > HEADER_LIMIT + BODY_LIMIT) {
            free(buf->base); finish_op(op, 502, "backend too large", 17); return;
        }
        char *grown = realloc(op->data, op->len + (size_t)nread + 1);
        if (!grown) { free(buf->base); finish_op(op, 502, "out of memory", 13); return; }
        op->data = grown;
        memcpy(op->data + op->len, buf->base, (size_t)nread);
        op->len += (size_t)nread; op->data[op->len] = 0;
    }
    free(buf->base);
    int64_t length = -1;
    int head = headers(op->data, op->len, &length);
    if (head < 0) { finish_op(op, 502, "backend framing", 15); return; }
    if (head > 0) {
        size_t body = op->len - (size_t)head;
        if (body > BODY_LIMIT || (length >= 0 && body > (size_t)length)) {
            finish_op(op, 502, "backend framing", 15); return;
        }
        if ((length >= 0 && body == (size_t)length) || (length < 0 && nread == UV_EOF)) {
            int status = 0; char version[16], extra;
            if (sscanf(op->data, "%15s %d%c", version, &status, &extra) != 3 ||
                (strcmp(version, "HTTP/1.1") && strcmp(version, "HTTP/1.0")) ||
                status < 200 || status > 599 || extra != ' ') {
                finish_op(op, 502, "backend status", 14); return;
            }
            finish_op(op, status, op->data + head, body); return;
        }
    }
    if (nread < 0) finish_op(op, 502, "backend disconnected", 20);
}
static void get_sent(uv_write_t *write, int status) {
    Op *op = write->data;
    if (op->closing) return;
    if (status < 0 || uv_read_start((uv_stream_t *)&op->tcp, alloc_read, get_read)) finish_op(op, 502, "backend write", 13);
}
static void get_connected(uv_connect_t *connect, int status) {
    Op *op = connect->data;
    if (op->closing) return;
    if (status < 0) { finish_op(op, 502, "backend connect", 15); return; }
    uv_buf_t buf = uv_buf_init(op->request, (unsigned int)strlen(op->request));
    op->write.data = op;
    if (uv_write(&op->write, (uv_stream_t *)&op->tcp, &buf, 1, get_sent)) finish_op(op, 502, "backend write", 13);
}
static void get_timeout(uv_timer_t *t) { finish_op(t->data, 504, "backend deadline", 16); }
bool r_get_timeout(int64_t id, int32_t token, int32_t port, Bytes path, int64_t timeout_ms) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    if (timeout_ms < 1) return false;
    if (port < 1 || port > 65535 || path.len < 1 || path.len > 256 || path.data[0] != '/') return false;
    for (int64_t i = 0; i < path.len; i++) if (path.data[i] <= 32 || path.data[i] >= 127) return false;
    Op *op = new_op(ctx, id, token, GET);
    if (!op) return false;
    if (uv_tcp_init(&ctx->loop, &op->tcp)) { close_op(op); return false; }
    op->tcp_on = 1; op->refs++; op->tcp.data = op;
    if (uv_timer_init(&ctx->loop, &op->timer)) { close_op(op); return false; }
    op->timer_on = 1; op->refs++; op->timer.data = op;
    snprintf(op->request, sizeof op->request, "GET %.*s HTTP/1.1\r\nHost: 127.0.0.1:%d\r\nConnection: close\r\n\r\n", (int)path.len, path.data, port);
    struct sockaddr_in addr;
    uv_ip4_addr("127.0.0.1", port, &addr);
    op->connect.data = op;
    if (uv_timer_start(&op->timer, get_timeout, (uint64_t)timeout_ms, 0) ||
        uv_tcp_connect(&op->connect, &op->tcp, (const struct sockaddr *)&addr, get_connected)) {
        close_op(op); return false;
    }
    return true;
}
static void work_cb(uv_work_t *work) {
    Op *op = work->data;
    uv_sleep((unsigned int)op->delay); // Test substitute for a blocking legacy driver.
}
static void after_work(uv_work_t *work, int status) {
    GandrTransport *ctx = ((Op *)work->data)->context;
    Op *op = work->data;
    ctx->work--;
    if (!op->closing) {
        Conn *c = lookup(ctx, op->owner);
        if (c && !c->replying && !emit(ctx, 2, op->owner, op->token, status ? 502 : 200, "", 0)) close_conn(c);
        detach_op(op);
    }
    free(op); ctx->ops--;
}
bool r_get(int64_t id, int32_t token, int32_t port, Bytes path) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    return r_get_timeout(id, token, port, path, ctx->deadline_ms);
}
bool r_request_timeout(int64_t id, int64_t timeout_ms) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    Conn *c = lookup(ctx, id);
    if (!c || c->replying || !c->dispatched || timeout_ms < 1 || timeout_ms > 60000) return false;
    return uv_timer_start(&c->deadline, deadline, (uint64_t)timeout_ms, 0) == 0;
}

bool r_work(int64_t id, int32_t token, int64_t delay_ms) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    if (delay_ms < 0 || delay_ms > 1000 || ctx->work >= ctx->work_limit) return false;
    Op *op = new_op(ctx, id, token, WORK);
    if (!op) return false;
    op->delay = (uint64_t)delay_ms; op->work.data = op;
    ctx->work++;
    if (ctx->work > ctx->work_peak) ctx->work_peak = ctx->work;
    if (uv_queue_work(&ctx->loop, &op->work, work_cb, after_work)) {
        ctx->work--; detach_op(op); free(op); ctx->ops--; return false;
    }
    return true;
}
bool r_reply(int64_t id, int32_t status, Bytes body) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    if (status < 200 || status > 599 || body.len < 0 || body.len > BODY_LIMIT) return false;
    return respond(lookup(ctx, id), status, (const char *)body.data, (size_t)body.len) != 0;
}
bool r_no_store(int64_t id) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; } Conn *c = lookup(ctx, id); if (!c || c->replying) return false; c->no_store = 1; return true; }
bool r_reply_type(int64_t id, int32_t status, int32_t mime, Bytes body) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    if (status < 200 || status > 599 || body.len < 0 || (uint64_t)body.len > response_limit(mime)) return false;
    return respond_as(lookup(ctx, id), status, (const char *)body.data, (size_t)body.len, mime) != 0;
}
int64_t r_now(void) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return 0; } uv_update_time(&ctx->loop); return (int64_t)uv_now(&ctx->loop); }
bool r_cancel(int64_t id, int32_t token) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    Conn *c = lookup(ctx, id);
    if (!c) return false;
    for (int i = 0; i < OPS_PER_CONNECTION; i++) {
        Op *op = c->ops[i];
        if (op && op->token == token) { ctx->cancelled++; close_op(op); return true; }
    }
    return false;
}
bool task_start(int32_t generation, int32_t slot, Bytes path) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    if (!ctx->current || generation < 1 || generation > 1000000000 || slot < 0 || slot > 1) return false;
    return r_get(ctx->current->id, generation * 2 + slot, ctx->port, path);
}
void task_cancel(void) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return; }
    Conn *c = ctx->current ? lookup(ctx, ctx->current->id) : NULL;
    if (c) cancel_tasks(c);
}
bool graph_start(int32_t scope, int32_t epoch, int32_t node, Bytes path) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    if (!ctx->current || scope < 1 || scope > 15 || epoch < 1 || epoch > 1000000 || node < 0 || node > 7) return false;
    int32_t token = scope * 134217728 + epoch * 8 + node;
    if (!r_get(ctx->current->id, token, ctx->port, path)) return false;
    Conn *c = lookup(ctx, ctx->current->id);
    if (!c) return false;
    for (int i = 0; i < OPS_PER_CONNECTION; i++) if (c->ops[i] && c->ops[i]->token == token) c->ops[i]->scope = scope;
    return true;
}
void graph_cancel(int32_t scope) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return; }
    Conn *c = ctx->current ? lookup(ctx, ctx->current->id) : NULL;
    if (!c) return;
    for (int i = 0; i < OPS_PER_CONNECTION; i++) {
        Op *op = c->ops[i];
        if (op && op->scope == scope) { ctx->cancelled++; close_op(op); }
    }
}
static void dev_watch_close(GandrTransport *ctx) {
    for (int i = 0; i < ctx->dev_watch_count; i++) {
        uv_fs_event_stop(&ctx->dev_changes[i]);
        uv_close((uv_handle_t *)&ctx->dev_changes[i], NULL);
    }
    ctx->dev_watch_count = 0;
    ctx->dev_watch_state = -1;
}
static void dev_watch_changed(uv_fs_event_t *handle, const char *name, int events, int status) {
    GandrTransport *ctx = handle->data;
    (void)events;
    if (ctx->dev_watch_state < 0) return;
    if (status < 0) {
        dev_watch_close(ctx);
    } else if (name) {
        if (handle == &ctx->dev_changes[0] && strcmp(name, "inputs.json") != 0) return;
        if (handle == &ctx->dev_changes[1]) {
            size_t size = strlen(name);
            if (size != 74 || memcmp(name, "page_", 5) || memcmp(name + size - 5, ".json", 5)) return;
        }
    }
    ctx->dev_watch_cursor = ctx->dev_watch_cursor == INT64_MAX ? 1 : ctx->dev_watch_cursor + 1;
    ctx->dev_watch_pending = 1;
    if (!name || handle == &ctx->dev_changes[0]) ctx->dev_inputs_changed = 1;
}
/* Development-only watches share the existing reactor. Their callbacks only
 * signal the Goose host; the coordinator and HTTP route own build policy. */
int64_t r_dev_watch_start(Bytes directory) {
    GandrTransport *ctx = bound_transport();
    if (!ctx || ctx->stopping) return 0;
    if (!ctx->dev_watch_state) {
        char path[4096];
        if (directory.len < 1 || directory.len > (int64_t)sizeof path - 8 || !directory.data) return 0;
        memcpy(path, directory.data, (size_t)directory.len);
        path[directory.len] = 0;
        for (int i = 0; i < 2; i++) {
            if (i == 1) memcpy(path + directory.len, "/status", 8);
            uv_fs_event_t *handle = &ctx->dev_changes[i];
            if (uv_fs_event_init(&ctx->loop, handle)) { dev_watch_close(ctx); return 0; }
            ctx->dev_watch_count++;
            handle->data = ctx;
            if (uv_fs_event_start(handle, dev_watch_changed, path, 0)) { dev_watch_close(ctx); return 0; }
        }
        ctx->dev_watch_state = 1;
        ctx->dev_watch_cursor = (int64_t)(uv_hrtime() & INT64_MAX);
        if (!ctx->dev_watch_cursor) ctx->dev_watch_cursor = 1;
    }
    return ctx->dev_watch_state > 0 ? ctx->dev_watch_cursor : 0;
}
int64_t r_dev_watch_cursor(void) {
    GandrTransport *ctx = bound_transport();
    return ctx && ctx->dev_watch_state > 0 ? ctx->dev_watch_cursor : 0;
}
bool r_dev_watch_take_inputs(void) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) return false;
    bool changed = ctx->dev_inputs_changed != 0;
    ctx->dev_inputs_changed = 0;
    return changed;
}
int32_t r_context_stop(GandrTransport *ctx) {
    if (!on_context_thread(ctx)) return UV_EPERM;
    if (!ctx->started) return UV_EINVAL;
    if (ctx->stopping) return 0;
    ctx->stopping = 1;
    dev_watch_close(ctx);
    if (ctx->group_joined) (void)gandr_worker_group_detach(ctx->group, ctx->group_index);
    else {
        uv_close((uv_handle_t *)&ctx->listener, NULL);
        uv_signal_stop(&ctx->term); uv_signal_stop(&ctx->intr);
        uv_close((uv_handle_t *)&ctx->term, NULL); uv_close((uv_handle_t *)&ctx->intr, NULL);
    }
    for (int i = 0; i < ctx->capacity; i++) if (ctx->slots[i]) close_conn(ctx->slots[i]);
    return 0;
}
static void shutdown_cb(uv_signal_t *signal, int signum) {
    (void)signum; r_context_stop(signal->data);
}
static int32_t start_error(const char *stage, int code) {
    fprintf(stderr, "reactor startup %s: %s (%d)\n", stage, uv_strerror(code), code);
    return code;
}
static uv_once_t pipe_once = UV_ONCE_INIT;
static int pipe_error;
static void ignore_broken_pipe(void) {
    if (signal(SIGPIPE, SIG_IGN) == SIG_ERR) pipe_error = uv_translate_sys_error(errno);
}
static void close_start_handle(uv_handle_t *handle, void *arg) {
    (void)arg; if (!uv_is_closing(handle)) uv_close(handle, NULL);
}
static void release_provider_lease(GandrTransport *ctx) {
    GandrTransport *expected = ctx;
    atomic_compare_exchange_strong(&shared_provider_owner, &expected, NULL);
}
int32_t r_start(int32_t port, int32_t capacity, int64_t deadline_ms, int32_t work_limit) {
    if (port < 1 || port > 65535 || capacity < 1 || capacity > SLOTS || deadline_ms < 1 || work_limit < 1) return UV_EINVAL;
    GandrTransport *ctx = current_transport;
    if (!ctx) {
        ctx = r_context_create(R_CONTEXT_SHARED_PROVIDERS);
        if (!ctx) return UV_ENOMEM;
        ctx->implicit = 1; current_transport = ctx;
    }
    if (ctx->started || ctx->loop_ready) return UV_EALREADY;
    int rc = 0;
    if (ctx->features & R_CONTEXT_SHARED_PROVIDERS) {
        GandrTransport *empty = NULL;
        if (!atomic_compare_exchange_strong(&shared_provider_owner, &empty, ctx)) { rc = UV_EBUSY; goto failed; }
    }
    uv_once(&pipe_once, ignore_broken_pipe);
    if (pipe_error) { rc = pipe_error; goto failed; }
    ctx->capacity = capacity; ctx->deadline_ms = deadline_ms; ctx->work_limit = work_limit; ctx->port = port; ctx->stopping = 0;
    ctx->slots = calloc((size_t)capacity, sizeof *ctx->slots);
    if (!ctx->slots) { rc = UV_ENOMEM; goto failed; }
    rc = uv_loop_init(&ctx->loop); if (rc) goto failed;
    ctx->loop_ready = 1; ctx->loop.data = ctx;
    rc = uv_tcp_init(&ctx->loop, &ctx->listener); if (rc) goto failed;
    ctx->listener.data = ctx;
    struct sockaddr_in addr;
    rc = uv_ip4_addr("127.0.0.1", port, &addr); if (rc) goto failed;
    rc = uv_tcp_bind(&ctx->listener, (const struct sockaddr *)&addr, 0); if (rc) goto failed;
    rc = uv_listen((uv_stream_t *)&ctx->listener, 4096, connected); if (rc) goto failed;
    rc = uv_signal_init(&ctx->loop, &ctx->term); if (rc) goto failed;
    ctx->term.data = ctx;
    rc = uv_signal_init(&ctx->loop, &ctx->intr); if (rc) goto failed;
    ctx->intr.data = ctx;
    rc = uv_signal_start(&ctx->term, shutdown_cb, SIGTERM); if (rc) goto failed;
    rc = uv_signal_start(&ctx->intr, shutdown_cb, SIGINT); if (rc) goto failed;
    ctx->started = 1; return 0;
failed:
    if (ctx->loop_ready) {
        uv_walk(&ctx->loop, close_start_handle, NULL);
        uv_run(&ctx->loop, UV_RUN_DEFAULT);
        uv_loop_close(&ctx->loop); ctx->loop_ready = 0;
    }
    free(ctx->slots); ctx->slots = NULL;
    release_provider_lease(ctx);
    if (ctx->implicit) r_context_destroy(ctx);
    return start_error("context initialization", rc);
}
/* Goose workers own this implicit context without exchanging native pointers.
 * Identity/Brotli owners deliberately leave gzip/auth/SQLite behind their
 * existing shared-provider lease. A live/bound context cannot be silently replaced. */
int32_t r_owner_start(int32_t port, int32_t capacity, int64_t deadline_ms, int32_t work_limit, int32_t features) {
    if (current_transport) return UV_EBUSY;
    if (features & ~R_CONTEXT_BROTLI) return UV_EINVAL;
    GandrTransport *ctx = r_context_create((uint32_t)features);
    if (!ctx) return UV_ENOMEM;
    ctx->implicit = 1; current_transport = ctx;
    int32_t rc = r_start(port, capacity, deadline_ms, work_limit);
    /* r_start cleans failed initialization itself; invalid arguments return
       before that path, so release an unstarted context still bound here. */
    if (rc && current_transport == ctx) r_context_destroy(ctx);
    return rc;
}
/* The initial application-worker profile excludes known singleton providers.
 * Metadata validation also catches first-party pure-Goose DB/auth packages. */
extern int64_t sqlite_open_memory(void) __attribute__((weak));
int64_t r_application_group_create(int32_t port, int32_t workers, int32_t capacity) {
    if (workers < 2 || workers > 16 || capacity < workers || capacity > SLOTS) return UV_EINVAL;
    if (auth_password_use_loop || auth_password_bind_context || db_async_use_loop ||
        db_async_bind_context || sqlite_open_memory) return UV_ENOTSUP;
    uv_once(&pipe_once, ignore_broken_pipe);
    if (pipe_error) return pipe_error;
    return gandr_worker_group_create(port, (uint32_t)workers, (uint32_t)capacity);
}
int32_t r_application_group_run(int64_t group) { return gandr_worker_group_run(group); }
int32_t r_application_group_stop(int64_t group) { return gandr_worker_group_stop(group); }
int32_t r_application_group_destroy(int64_t group) { return gandr_worker_group_destroy(group); }
int32_t r_application_worker_index(void) {
    GandrTransport *ctx = bound_transport(); return ctx && ctx->group_joined ? (int32_t)ctx->group_index : -1;
}
int32_t r_application_worker_start(int64_t group, int32_t index, int64_t deadline_ms, int32_t work_limit) {
    if (current_transport) return UV_EBUSY;
    if (index < 0 || deadline_ms < 1 || work_limit < 1 || work_limit > 16) return UV_EINVAL;
    int port = gandr_worker_group_worker_port(group, (uint32_t)index);
    int capacity = gandr_worker_group_worker_capacity(group, (uint32_t)index);
    if (port < 1 || capacity < 1) return UV_EINVAL;
    GandrTransport *ctx = r_context_create(R_CONTEXT_BROTLI);
    if (!ctx) return UV_ENOMEM;
    ctx->implicit = 1; ctx->group = group; ctx->group_index = (uint32_t)index;
    ctx->port = port; ctx->capacity = capacity; ctx->deadline_ms = deadline_ms; ctx->work_limit = work_limit;
    current_transport = ctx;
    ctx->slots = calloc((size_t)capacity, sizeof *ctx->slots);
    if (!ctx->slots) { r_context_destroy(ctx); return UV_ENOMEM; }
    int rc = uv_loop_init(&ctx->loop);
    if (rc) { r_context_destroy(ctx); return rc; }
    ctx->loop_ready = 1; ctx->loop.data = ctx;
    rc = gandr_worker_group_join(group, (uint32_t)index, &ctx->loop, ctx, application_attach, application_stop);
    if (rc) {
        (void)uv_loop_close(&ctx->loop); ctx->loop_ready = 0;
        r_context_destroy(ctx); return rc;
    }
    ctx->group_joined = 1; ctx->started = 1; return 0;
}
int32_t r_owner_stop(void) {
    GandrTransport *ctx = bound_transport();
    return ctx ? r_context_stop(ctx) : UV_EINVAL;
}
int32_t r_next(void) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return 0; }
    free(ctx->current); ctx->current = NULL;
    for (;;) {
        if (ctx->events_since_poll >= 64) {
            ctx->polling = 1; uv_run(&ctx->loop, UV_RUN_NOWAIT); ctx->polling = 0;
            ctx->events_since_poll = 0;
        }
        if (ctx->write_head) {
            Conn *c = ctx->write_head; ctx->write_head = c->write_next;
            if (!ctx->write_head) ctx->write_tail = NULL;
            uv_write_cb callback = c->immediate_write;
            c->write_next = NULL; c->immediate_write = NULL;
            if (!c->closing) callback(&c->write, 0);
            release_conn(c);
        }
        if (ctx->dev_watch_pending) {
            ctx->dev_watch_pending = 0;
            return 7;
        }
        if (ctx->head) {
            Event *e = ctx->head;
            ctx->head = e->next; if (!ctx->head) ctx->tail = NULL;
            ctx->events--; ctx->event_bytes -= e->len;
            if (e->kind != 3 && e->kind != 4 && (!lookup(ctx, e->id) || lookup(ctx, e->id)->replying)) { free(e); continue; }
            ctx->current = e; ctx->events_since_poll++; return e->kind;
        }
        if (ctx->write_head) continue;
        ctx->polling = 1; int alive = uv_run(&ctx->loop, UV_RUN_ONCE); ctx->polling = 0;
        if (!alive) {
            if (ctx->head || ctx->write_head || ctx->dev_watch_pending) continue;
            return 0;
        }
    }
}
int64_t r_id(void) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return 0; } return ctx->current ? ctx->current->id : 0; }
// Stable request epoch for development metadata snapshots; safe before startup.
int64_t r_request_epoch(void) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return 0; } return ctx->current ? ctx->current->id : 0; }
int32_t r_token(void) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return 0; } return ctx->current ? ctx->current->token : 0; }
int32_t r_status(void) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return 0; } return ctx->current ? ctx->current->status : 0; }
/* Private HTTP-policy handoff. Headers are checked; body size is bounded. */
static Conn *policy_request(GandrTransport *ctx, int64_t id) {
    if (!ctx || !ctx->current || ctx->current->kind != 6 || ctx->current->id != id) return NULL;
    Conn *c = lookup(ctx, id);
    return c && c->policy_pending && !c->replying ? c : NULL;
}
int64_t r_http_policy_head(int64_t id, gs_rref out) {
    GandrTransport *ctx = bound_transport();
    Conn *c = policy_request(ctx, id);
    if (!c) return 0;
    gs_bld_append(out, c->input, c->body_start);
    return ((int64_t)ctx->port << 4) | (c->rpc ? 1 : 2) | (!strcmp(c->method, "POST") ? 4 : 0);
}
bool r_http_policy_accept(int64_t id) {
    GandrTransport *ctx = bound_transport();
    Conn *c = policy_request(ctx, id);
    if (!c) return false;
    c->policy_pending = 0;
    // Admission and body completion are separate: no application sees a prefix.
    if (c->used < c->body_start + c->body_len) return false;
    c->dispatched = 1; ctx->current->kind = 1;
    return true;
}
bool r_http_policy_reject(int64_t id, int32_t status, Bytes body) {
    GandrTransport *ctx = bound_transport();
    Conn *c = policy_request(ctx, id);
    if (!c || (status != 400 && status != 403 && status != 415) ||
        body.len < 0 || body.len > 64 || (body.len && !body.data)) return false;
    if (!respond(c, status, (const char *)body.data, (size_t)body.len)) return false;
    c->policy_pending = 0; return true;
}
bool r_request_body(int64_t id, gs_rref out) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    Conn *c = lookup(ctx, id);
    if (!c || (!c->rpc && !c->auth) || !c->dispatched) return false;
    gs_bld_append(out, c->input + c->body_start, c->body_len); return true;
}
bool r_request_method(int64_t id, gs_rref out) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    Conn *c = lookup(ctx, id);
    if (!c || !c->dispatched) return false;
    gs_bld_append(out, c->method, strlen(c->method)); return true;
}
bool r_request_alive(int64_t id) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    Conn *c = lookup(ctx, id);
    return c && c->dispatched && !c->closing && !c->replying;
}
bool r_request_headers_valid(int64_t id) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    Conn *c = lookup(ctx, id); if (!c || !c->dispatched) return false;
    const char *names[] = {"Host", "Origin", "Cookie", "Sec-Fetch-Site"};
    for (size_t i = 0; i < sizeof names / sizeof names[0]; i++) {
        const char *v = NULL; size_t n = 0;
        if (request_field(c->input, c->body_start, names[i], &v, &n) < 0) return false;
    }
    return true;
}
bool r_request_header(int64_t id, Bytes name, gs_rref out) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    Conn *c = lookup(ctx, id); const char *value = NULL; size_t size = 0;
    if (!c || !c->dispatched || !name.data || name.len < 1 || name.len > 64) return false;
    char key[65]; memcpy(key, name.data, (size_t)name.len); key[name.len] = 0;
    if (request_field(c->input, c->body_start, key, &value, &size) != 1) return false;
    gs_bld_append(out, value, size); return true;
}
bool r_reply_cookie(int64_t id, int32_t status, Bytes body, Bytes cookie) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    Conn *c = lookup(ctx, id);
    if (!c || (!c->auth && !c->rpc) || !cookie.data || cookie.len != 78 || body.len < 0 || body.len > BODY_LIMIT || (body.len && !body.data)) return false;
    char value[257]; memcpy(value, cookie.data, (size_t)cookie.len); value[cookie.len] = 0;
    return respond_cookie(c, status, (const char *)body.data, (size_t)body.len, 0, value) != 0;
}
bool r_reply_clear_cookie(int64_t id, int32_t status, Bytes body) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return false; }
    Conn *c = lookup(ctx, id); if (!c || (!c->auth && !c->rpc) || body.len < 0 || body.len > BODY_LIMIT || (body.len && !body.data)) return false;
    return respond_cookie(c, status, (const char *)body.data, (size_t)body.len, 0,
        "gandr_session=") != 0;
}
void r_data(gs_rref out) {
    GandrTransport *ctx = bound_transport();
    if (!ctx || !ctx->current) { return; } gs_bld_append(out, ctx->current->data, ctx->current->len); }
void r_stats(gs_rref out) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) { return; }
    char buf[2048];
    int n = snprintf(buf, sizeof buf,
        "{\"loop_threads\":1,\"slot_capacity\":%d,\"slot_bytes\":%zu,\"active_connections\":%d,\"peak_connections\":%d,"
        "\"input_live\":%zu,\"input_pool_count\":%zu,\"input_pool_bytes\":%zu,\"input_allocations\":%" PRIu64 ",\"input_reuses\":%" PRIu64 ","
        "\"active_ops\":%d,\"blocking_inflight\":%d,\"blocking_peak\":%d,\"blocking_limit\":%d,"
        "\"accepted\":%" PRId64 ",\"responses\":%" PRId64 ",\"rejected\":%" PRId64 ","
        "\"timeouts\":%" PRId64 ",\"idle_timeouts\":%" PRId64 ",\"cancelled_ops\":%" PRId64 ",\"dropped_events\":%" PRId64 ","
        "\"queued_events\":%d,\"event_peak\":%d,\"output_bytes\":%zu,\"brotli_live\":%u,\"brotli_bytes\":%zu,"
        "\"try_write_bytes\":%" PRIu64 ",\"copied_write_bytes\":%" PRIu64 ",\"try_write_full\":%" PRIu64 ","
        "\"try_write_partial\":%" PRIu64 ",\"try_write_blocked\":%" PRIu64 ",\"libuv\":\"%s\"}",
        ctx->capacity, (size_t)ctx->capacity * sizeof *ctx->slots, ctx->active, ctx->peak,
        ctx->input_live, ctx->input_pool_count, ctx->input_pool_bytes, ctx->input_allocations, ctx->input_reuses,
        ctx->ops, ctx->work, ctx->work_peak, ctx->work_limit, ctx->accepted, ctx->completed,
        ctx->rejected, ctx->timed_out, ctx->idle_timed_out, ctx->cancelled, ctx->dropped, ctx->events, ctx->event_peak, ctx->output_bytes, ctx->brotli.live, ctx->brotli.used,
        ctx->try_write_bytes, ctx->copied_write_bytes, ctx->try_write_full, ctx->try_write_partial, ctx->try_write_blocked, uv_version_string());
    if (n > 0 && (size_t)n < sizeof buf) gs_bld_append(out, buf, (size_t)n);
}
int32_t r_finish(void) {
    GandrTransport *ctx = bound_transport();
    if (!ctx) return UV_EINVAL;
    if (ctx->polling || ctx->write_head || ctx->input_live || uv_loop_alive(&ctx->loop)) return UV_EBUSY;
    if (ctx->auth_attached) {
        if (!auth_password_release_context || !auth_password_release_context(&ctx->loop, ctx)) return UV_EBUSY;
        ctx->auth_attached = 0;
    }
    if (ctx->db_attached) {
        if (!db_async_release_context || !db_async_release_context(&ctx->loop, ctx)) return UV_EBUSY;
        ctx->db_attached = 0;
    }
    if (!gandr_codec_owner_release(&ctx->brotli)) return UV_EBUSY;
    int rc = uv_loop_close(&ctx->loop);
    if (rc) return rc;
    if (ctx->group_joined) {
        rc = gandr_worker_group_leave(ctx->group, ctx->group_index);
        if (rc) return rc;
        ctx->group_joined = 0;
    }
    ctx->loop_ready = 0; ctx->started = 0;
    ctx->dev_watch_state = 0; ctx->dev_watch_pending = 0; ctx->dev_inputs_changed = 0;
    free_input_pool(ctx);
    free(ctx->slots); ctx->slots = NULL;
    free(ctx->current); ctx->current = NULL;
    while (ctx->head) { Event *next = ctx->head->next; free(ctx->head); ctx->head = next; }
    ctx->tail = NULL; ctx->events = 0; ctx->event_bytes = 0;
    if (ctx->features & R_CONTEXT_SHARED_PROVIDERS) {
        gandr_gzip_shutdown(); gandr_gzip.attempted = 0;
    }
    release_provider_lease(ctx);
    if (ctx->implicit) return r_context_destroy(ctx);
    return 0;
}

/* Kept in the transport translation unit for existing consumer .build files. */
#include "native/worker_group.c"
