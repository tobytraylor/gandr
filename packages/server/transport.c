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
    uv_timer_t deadline;
    uv_write_t write;
    uv_shutdown_t shutdown;
    int refs, closing, dispatched, replying;
    int http11, streaming, stream_busy, stream_ending;
    int64_t id;
    size_t used, output_len;
    char input[HEADER_LIMIT + AUTH_BODY_LIMIT + 1];
    int rpc, auth, no_store;
    char method[8];
    size_t body_start, body_len;
    char *output;
    GandrEncoding encodings;
    ResponseCodec *codec;
    Op *ops[OPS_PER_CONNECTION];
};
enum { TIMER = 1, GET = 2, WORK = 3 };
struct Op {
    uv_tcp_t tcp;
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
static struct {
    uv_loop_t loop;
    uv_tcp_t listener;
    uv_signal_t term, intr;
    Conn *slots[SLOTS];
    Event *head, *tail, *current;
    int capacity, stopping, active, peak, ops, work, work_peak, work_limit;
    int port;
    int events, event_peak;
    int events_since_poll;
    int64_t next_id, deadline_ms, accepted, completed, rejected, timed_out, idle_timed_out, cancelled, dropped;
    size_t event_bytes, output_bytes;
} s;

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
static ResponseCodec *response_codec_open(int kind) {
    ResponseCodec *codec = calloc(1, sizeof *codec);
    if (!codec) return NULL;
    codec->kind = kind;
    if (kind == GANDR_GZIP || kind == GANDR_DEFLATE) {
        codec->gzip = gandr_gzip_open(kind == GANDR_DEFLATE ? 1 : 0);
        if (codec->gzip >= 0) return codec;
    } else if (kind == GANDR_BROTLI) {
        codec->brotli = gandr_codec_open(kind);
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
static int response_encoding(Conn *c, int eligible) {
    if (!eligible || !c->encodings.present)
        return gandr_encoding_select(&c->encodings, 0, 0, 0);
    return gandr_encoding_select(&c->encodings, eligible,
        (c->encodings.q[1] > 0 || c->encodings.q[3] > 0) && gandr_gzip_available(),
        c->encodings.q[2] > 0 && gandr_codec_available(GANDR_BROTLI));
}
static const char *response_coding(int encoding) {
    return encoding == GANDR_GZIP ? "Content-Encoding: gzip\r\n" :
        encoding == GANDR_DEFLATE ? "Content-Encoding: deflate\r\n" :
        encoding == GANDR_BROTLI ? "Content-Encoding: br\r\n" : "";
}

/* Optional auth package bridge. The weak declaration keeps the transport
 * buildable when the auth package is not included; the reactor calls
 * r_auth_attach() immediately after r_start when it is enabled. */
extern void auth_password_use_loop(uv_loop_t *) __attribute__((weak));
void r_auth_attach(void) {
    if (auth_password_use_loop) auth_password_use_loop(&s.loop);
}

extern void db_async_use_loop(uv_loop_t *) __attribute__((weak));
void r_db_attach(void) { if (db_async_use_loop) db_async_use_loop(&s.loop); }

static void close_conn(Conn *c);
static void close_op(Op *op);
static int respond(Conn *c, int status, const char *body, size_t len);
static Conn *lookup(int64_t id) {
    if (id <= 0) return NULL;
    Conn *c = s.slots[(uint64_t)id % SLOTS];
    return c && c->id == id && !c->closing ? c : NULL;
}
static int emit(int kind, int64_t id, int token, int status, const char *data, size_t len) {
    if (len > BODY_LIMIT || s.events >= EVENT_LIMIT || s.event_bytes + len > BYTE_LIMIT) {
        s.dropped++; return 0;
    }
    Event *e = malloc(sizeof *e + len);
    if (!e) { s.dropped++; return 0; }
    *e = (Event){ .kind = kind, .id = id, .token = token, .status = status, .len = len };
    if (len) memcpy(e->data, data, len);
    if (s.tail) s.tail->next = e; else s.head = e;
    s.tail = e;
    s.events++;
    s.event_bytes += len;
    if (s.events > s.event_peak) s.event_peak = s.events;
    return 1;
}
/* A worker completion wakes the Goose reactor even when no socket event is
 * pending. The auth provider consumes this as a service opportunity (kind 4). */
void r_host_wake(void) { emit(4, 0, 0, 0, NULL, 0); }
void r_auth_wake(void) { r_host_wake(); }
bool r_host_complete(int64_t id,int32_t tag,int32_t status,Bytes body) {
    Conn *c = lookup(id);
    if (!c || !c->dispatched || c->replying || tag<=0 || status<100 || status>599 || body.len<0 || body.len>4096 || (body.len && !body.data)) return false;
    return emit(2,id,tag,status,(const char *)body.data,(size_t)body.len)!=0;
}
static void detach_op(Op *op) {
    Conn *c = lookup(op->owner);
    if (c) for (int i = 0; i < OPS_PER_CONNECTION; i++) if (c->ops[i] == op) c->ops[i] = NULL;
}
static void op_freed(uv_handle_t *h) {
    Op *op = h->data;
    if (--op->refs == 0) { free(op->data); free(op); s.ops--; }
}
static void close_op(Op *op) {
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
    if (!op->refs) { free(op->data); free(op); s.ops--; }
}
static void finish_op(Op *op, int status, const char *body, size_t len) {
    Conn *c = lookup(op->owner);
    if (!op->closing && c && !c->replying && !emit(2, op->owner, op->token, status, body, len)) close_conn(c);
    close_op(op);
}
static void conn_freed(uv_handle_t *h) {
    Conn *c = h->data;
    if (--c->refs == 0) {
        s.output_bytes -= c->output_len;
        free(c->output); free(c);
    }
}
static void cancel_tasks(Conn *c) {
    for (int i = 0; i < OPS_PER_CONNECTION; i++) {
        Op *op = c->ops[i];
        c->ops[i] = NULL;
        if (op) { s.cancelled++; close_op(op); }
    }
}
static void close_conn(Conn *c) {
    if (c->closing) return;
    cancel_tasks(c);
    c->closing = 1;
    response_codec_close(c->codec); c->codec = NULL;
    s.slots[(uint64_t)c->id % SLOTS] = NULL;
    s.active--;
    emit(3, c->id, 0, 0, NULL, 0);
    uv_read_stop((uv_stream_t *)&c->tcp);
    uv_timer_stop(&c->deadline);
    uv_close((uv_handle_t *)&c->tcp, conn_freed);
    uv_close((uv_handle_t *)&c->deadline, conn_freed);
}
static void client_read(uv_stream_t *stream, ssize_t nread, const uv_buf_t *buf);
static void alloc_read(uv_handle_t *h, size_t suggested, uv_buf_t *buf);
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
    // Send FIN, then drain unread input briefly. Closing a rejected request with
    // unread bytes immediately can reset TCP and hide the HTTP error response.
    if (uv_read_start((uv_stream_t *)&c->tcp, alloc_read, client_read)) { close_conn(c); return; }
    c->shutdown.data = c;
    if (uv_shutdown(&c->shutdown, (uv_stream_t *)&c->tcp, shut_down)) close_conn(c);
}
static void stream_written(uv_write_t *w, int status) {
    Conn *c = w->data;
    s.output_bytes -= c->output_len;
    free(c->output); c->output = NULL; c->output_len = 0;
    c->stream_busy = 0;
    if (c->closing) return;
    if (status < 0) { close_conn(c); return; }
    if (c->stream_ending) { written(w, status); return; }
    // A drain is a producer wakeup, not a task completion. IDs remain monotonic.
    if (!emit(5, c->id, 0, 0, NULL, 0)) close_conn(c);
}
static int stream_submit(Conn *c, const char *prefix, size_t prefix_len,
                         const char *body, size_t body_len, const char *suffix, size_t suffix_len) {
    size_t size = prefix_len + body_len + suffix_len;
    if (s.output_bytes + size > BYTE_LIMIT) return -1;
    char *copy = malloc(size);
    if (!copy) return -1;
    memcpy(copy, prefix, prefix_len);
    if (body_len) memcpy(copy + prefix_len, body, body_len);
    if (suffix_len) memcpy(copy + prefix_len + body_len, suffix, suffix_len);
    c->output = copy; c->output_len = size; c->stream_busy = 1;
    s.output_bytes += size;
    uv_buf_t buf = uv_buf_init(copy, (unsigned int)size); c->write.data = c;
    if (uv_write(&c->write, (uv_stream_t *)&c->tcp, &buf, 1, stream_written)) {
        s.output_bytes -= size; free(copy); c->output = NULL; c->output_len = 0;
        c->stream_busy = 0; close_conn(c); return -1;
    }
    return 1;
}
// Return 1 on acceptance, 0 only when this connection's write must drain,
// and -1 on invalid input/admission failure. No Goose pointer is retained.
int32_t r_stream_begin(int64_t id, int32_t status, int32_t mime) {
    Conn *c = lookup(id);
    if (!c || !c->dispatched || c->replying || c->streaming || !c->http11 ||
        c->rpc || c->auth || status != 200 || (mime != 0 && mime != 1 && mime != 5)) return -1;
    int encoding = response_encoding(c, mime != 5);
    if (encoding < 0) { respond(c, 406, "no acceptable encoding", 22); return -1; }
    if (encoding && !(c->codec = response_codec_open(encoding))) {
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
    Conn *c = lookup(id);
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
    Conn *c = lookup(id);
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
    if (result > 0) { c->stream_ending = 1; c->replying = 1; cancel_tasks(c); s.completed++; }
    return result;
}
bool r_stream_abort(int64_t id) {
    Conn *c = lookup(id); if (!c || !c->streaming) return false;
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
static int respond_cookie(Conn *c, int status, const char *body, size_t len, int mime, const char *cookie) {
    if (cookie && !valid_cookie(cookie)) return 0;
    if (!c || c->closing || c->replying || c->streaming || len > response_limit(mime)) return 0;
    if (mime < 0 || mime > 13) return 0;
    int eligible = status == 200 && !c->auth && !c->rpc && !cookie && compressible(mime);
    int encoding = status == 200 && !(len < 256 && c->encodings.q[0] > 0) ? response_encoding(c, eligible) : 0;
    if (encoding < 0) { status = 406; body = "no acceptable encoding"; len = 22; mime = 0; encoding = 0; }
    if (len < 256 && c->encodings.q[0] > 0) encoding = 0;
    unsigned char *encoded = NULL;
    if (encoding) {
        ResponseCodec *codec = response_codec_open(encoding);
        size_t capacity = len + len / 8 + 65536, used = 0, at = 0;
        if (codec && capacity <= BYTE_LIMIT && s.output_bytes <= BYTE_LIMIT - capacity)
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
        "Content-Type: %s\r\nConnection: close\r\n%s%s%s%s%s%s%s\r\n", status, reason, len, types[mime],
        cache, vary, eligible ? "Vary: Accept-Encoding\r\n" : "", response_coding(encoding),
        set, cookie ? cookie : "", suffix);
    if (n < 0 || (size_t)n >= sizeof head) { free(encoded); return 0; }
    if (s.output_bytes + n + len > BYTE_LIMIT) { free(encoded); close_conn(c); return 0; }
    c->output = malloc((size_t)n + len);
    if (!c->output) { free(encoded); close_conn(c); return 0; }
    memcpy(c->output, head, n);
    if (len) memcpy(c->output + n, body, len);
    free(encoded);
    c->output_len = (size_t)n + len;
    s.output_bytes += c->output_len;
    c->replying = 1;
    cancel_tasks(c);
    uv_read_stop((uv_stream_t *)&c->tcp);
    // Keep the absolute deadline armed: a stalled reader cannot retain a write forever.
    uv_buf_t buf = uv_buf_init(c->output, (unsigned int)c->output_len);
    c->write.data = c;
    int rc = uv_write(&c->write, (uv_stream_t *)&c->tcp, &buf, 1, written);
    if (rc) { close_conn(c); return 0; }
    s.completed++;
    return 1;
}
static int respond_as(Conn *c, int status, const char *body, size_t len, int mime) {
    return respond_cookie(c, status, body, len, mime, NULL);
}
static int respond(Conn *c, int status, const char *body, size_t len) { return respond_as(c, status, body, len, 0); }
static void idle_deadline(uv_timer_t *t) {
    // Browsers can open speculative sockets before sending a request. There is
    // no HTTP request to answer yet; expire unused admission silently.
    s.idle_timed_out++;
    close_conn(t->data);
}
static void deadline(uv_timer_t *t) {
    Conn *c = t->data;
    s.timed_out++;
    if (c->replying || c->streaming) { close_conn(c); return; }
    respond(c, 504, "request deadline", 16);
    // Give the small timeout response a bounded opportunity to flush.
    uv_timer_start(&c->deadline, deadline, 100, 0);
}
static void alloc_read(uv_handle_t *h, size_t suggested, uv_buf_t *buf) {
    (void)h; (void)suggested;
    buf->base = malloc(8192); buf->len = buf->base ? 8192 : 0;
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
static int request_encodings(Conn *c, size_t head) {
    gandr_encoding_init(&c->encodings);
    const char *p = memmem(c->input, head, "\r\n", 2);
    if (!p) return 0;
    p += 2;
    while (p < c->input + head - 2) {
        const char *end = memmem(p, (size_t)(c->input + head - p), "\r\n", 2);
        if (!end) return 0;
        const char *colon = memchr(p, ':', (size_t)(end - p));
        if (colon && colon - p == 15 && !strncasecmp(p, "Accept-Encoding", 15) &&
            !gandr_encoding_add(&c->encodings, colon + 1, (size_t)(end - colon - 1))) return 0;
        p = end + 2;
    }
    gandr_encoding_finish(&c->encodings); return 1;
}
static int rpc_headers(Conn *c, size_t head) {
    const char *v = NULL; size_t n = 0;
    if (request_field(c->input, head, "X-GSX-RPC", &v, &n) != 1 || n != 1 || *v != '1') return 403;
    if (request_field(c->input, head, "Content-Type", &v, &n) != 1 ||
        n != strlen("application/octet-stream") || strncasecmp(v, "application/octet-stream", n)) return 415;
    const char *host = NULL; size_t host_len = 0; char numeric[64], named[64];
    snprintf(numeric, sizeof numeric, "127.0.0.1:%d", s.port); snprintf(named, sizeof named, "localhost:%d", s.port);
    if (request_field(c->input, head, "Host", &host, &host_len) != 1 ||
        !((host_len == strlen(numeric) && !memcmp(host, numeric, host_len)) ||
          (host_len == strlen(named) && !memcmp(host, named, host_len)))) return 403;
    int has_origin = request_field(c->input, head, "Origin", &v, &n);
    if (has_origin < 0 || (has_origin && (n != 7 + host_len || memcmp(v, "http://", 7) || memcmp(v + 7, host, host_len)))) return 403;
    int has_site = request_field(c->input, head, "Sec-Fetch-Site", &v, &n);
    if (has_site < 0 || (has_site && (n != 11 || memcmp(v, "same-origin", 11)))) return 403;
    return 0;
}
static int auth_headers(Conn *c, size_t head) {
    const char *host = NULL, *origin = NULL; size_t host_len = 0, origin_len = 0;
    char numeric[64], named[64];
    snprintf(numeric, sizeof numeric, "127.0.0.1:%d", s.port);
    snprintf(named, sizeof named, "localhost:%d", s.port);
    if (request_field(c->input, head, "Host", &host, &host_len) != 1 ||
        !((host_len == strlen(numeric) && !memcmp(host, numeric, host_len)) ||
          (host_len == strlen(named) && !memcmp(host, named, host_len)))) return 403;
    const char *marker = NULL; size_t marker_len = 0;
    if (!strcmp(c->method, "POST") &&
        (request_field(c->input, head, "X-Gandr-Auth", &marker, &marker_len) != 1 ||
         marker_len != 1 || marker[0] != '1')) return 403;
    int has_origin = request_field(c->input, head, "Origin", &origin, &origin_len);
    if (has_origin < 0) return 403;
    if (has_origin) {
        if (origin_len != 7 + host_len || memcmp(origin, "http://", 7) ||
            memcmp(origin + 7, host, host_len)) return 403;
    } else if (!strcmp(c->method, "POST")) { return 403; }
    const char *site = NULL; size_t site_len = 0;
    int has_site = request_field(c->input, head, "Sec-Fetch-Site", &site, &site_len);
    if (has_site < 0 || (!strcmp(c->method, "POST") && has_site && (site_len != 11 || memcmp(site, "same-origin", 11)))) return 403;
    const char *cookie = NULL; size_t cookie_len = 0;
    if (request_field(c->input, head, "Cookie", &cookie, &cookie_len) < 0) return 400;
    return 0;
}
static void client_read(uv_stream_t *stream, ssize_t nread, const uv_buf_t *buf) {
    Conn *c = stream->data;
    if (nread < 0) { free(buf->base); close_conn(c); return; }
    if (nread == 0) { free(buf->base); return; }
    if (c->replying) { free(buf->base); return; }
    if (c->dispatched) { free(buf->base); close_conn(c); return; }
    if (c->used == 0 && uv_timer_start(&c->deadline, deadline, (uint64_t)s.deadline_ms, 0)) {
        free(buf->base); close_conn(c); return;
    }
    if (c->used + (size_t)nread > sizeof c->input - 1) {
        free(buf->base); respond(c, 431, "request buffer full", 19); return;
    }
    memcpy(c->input + c->used, buf->base, (size_t)nread);
    c->used += (size_t)nread; c->input[c->used] = 0;
    free(buf->base);
    int64_t length;
    int head = headers(c->input, c->used, &length);
    if (!head) return;
    if (head < 0) { respond(c, head == -2 ? 431 : 400, "invalid request framing", 23); return; }
    if (!request_encodings(c, (size_t)head)) { respond(c, 400, "invalid Accept-Encoding", 23); return; }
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
    c->auth = !strncmp(path, "/_gandr/auth/", 13) || !strcmp(path, "/auth-app");
    snprintf(c->method, sizeof c->method, "%s", method);
    int post = !strcmp(method, "POST");
    if ((c->rpc && !post) || (c->auth && !post && strcmp(method, "GET")) ||
        (!c->rpc && !c->auth && strcmp(method, "GET"))) { respond(c, 405, "method not allowed", 18); return; }
    if (c->rpc) {
        if (length < 0) { respond(c, 400, "Content-Length required", 23); return; }
        if (length > (!strncmp(path, "/_gsx/rpc/v5/", 13) ? RPC_BODY_LIMIT : RPC_LEGACY_BODY_LIMIT)) { respond(c, 413, "RPC body too large", 18); return; }
        int failure = rpc_headers(c, (size_t)head);
        if (failure) { respond(c, failure, "invalid RPC headers", 19); return; }
    } else if (c->auth) {
        if (post && (length < 0 || length > AUTH_BODY_LIMIT)) { respond(c, length > AUTH_BODY_LIMIT ? 413 : 400, "auth body invalid", 17); return; }
        if (post) {
            const char *type = NULL; size_t type_len = 0;
            if (request_field(c->input, (size_t)head, "Content-Type", &type, &type_len) != 1 ||
                type_len != strlen("application/octet-stream") ||
                strncasecmp(type, "application/octet-stream", type_len)) {
                respond(c, 415, "auth content type required", 27); return;
            }
        }
        int failure = auth_headers(c, (size_t)head);
        if (failure) { respond(c, failure, "invalid auth origin", 19); return; }
    } else if (length > 0) { respond(c, 400, "GET body unsupported", 20); return; }
    size_t expected = (size_t)head + (length > 0 ? (size_t)length : 0);
    if (c->used > expected) { respond(c, 400, "invalid request framing", 23); return; }
    if (c->used < expected) return;
    c->body_start = (size_t)head; c->body_len = length > 0 ? (size_t)length : 0;
    c->dispatched = 1;
    if (!emit(1, c->id, 0, 0, path, strlen(path))) close_conn(c);
    // Continue reading to notice disconnects while application tasks are pending.
}
static void reject_closed(uv_handle_t *h) { free(h); }
static void connected(uv_stream_t *listener, int status) {
    if (status < 0 || s.stopping) return;
    if (s.active >= s.capacity) {
        // Accept then close without allocating a request frame. This is connection admission.
        uv_tcp_t *rejected = malloc(sizeof *rejected);
        if (!rejected) return;
        if (uv_tcp_init(&s.loop, rejected)) { free(rejected); return; }
        uv_accept(listener, (uv_stream_t *)rejected);
        uv_close((uv_handle_t *)rejected, reject_closed);
        s.rejected++; return;
    }
    Conn *c = calloc(1, sizeof *c);
    if (!c) return;
    gandr_encoding_init(&c->encodings);
    if (uv_tcp_init(&s.loop, &c->tcp)) { free(c); return; }
    c->tcp.data = c;
    if (uv_accept(listener, (uv_stream_t *)&c->tcp)) { uv_close((uv_handle_t *)&c->tcp, reject_closed); return; }
    if (uv_timer_init(&s.loop, &c->deadline)) { uv_close((uv_handle_t *)&c->tcp, reject_closed); return; }
    c->deadline.data = c; c->refs = 2;
    // Skip still-occupied slots on ID wrap modulo the bounded table.
    do { c->id = ++s.next_id; } while (s.slots[(uint64_t)c->id % SLOTS]);
    s.slots[(uint64_t)c->id % SLOTS] = c;
    s.active++; s.accepted++;
    if (s.active > s.peak) s.peak = s.active;
    uv_tcp_nodelay(&c->tcp, 1);
    uv_timer_start(&c->deadline, idle_deadline, IDLE_CONNECTION_MS, 0);
    if (uv_read_start((uv_stream_t *)&c->tcp, alloc_read, client_read)) close_conn(c);
}
static Op *new_op(int64_t id, int token, int type) {
    Conn *c = lookup(id);
    if (!c || c->replying || s.ops >= OP_LIMIT) return NULL;
    int slot = 0;
    while (slot < OPS_PER_CONNECTION && c->ops[slot]) slot++;
    if (slot == OPS_PER_CONNECTION) return NULL;
    Op *op = calloc(1, sizeof *op);
    if (!op) return NULL;
    op->type = type; op->owner = id; op->token = token;
    c->ops[slot] = op; s.ops++;
    return op;
}
static void timer_done(uv_timer_t *timer) { finish_op(timer->data, 200, "", 0); }
bool r_timer(int64_t id, int32_t token, int64_t delay_ms) {
    if (delay_ms < 0 || delay_ms > 60000) return false;
    Op *op = new_op(id, token, TIMER);
    if (!op) return false;
    if (uv_timer_init(&s.loop, &op->timer)) { close_op(op); return false; }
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
    if (timeout_ms < 1) return false;
    if (port < 1 || port > 65535 || path.len < 1 || path.len > 256 || path.data[0] != '/') return false;
    for (int64_t i = 0; i < path.len; i++) if (path.data[i] <= 32 || path.data[i] >= 127) return false;
    Op *op = new_op(id, token, GET);
    if (!op) return false;
    if (uv_tcp_init(&s.loop, &op->tcp)) { close_op(op); return false; }
    op->tcp_on = 1; op->refs++; op->tcp.data = op;
    if (uv_timer_init(&s.loop, &op->timer)) { close_op(op); return false; }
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
    Op *op = work->data;
    s.work--;
    if (!op->closing) {
        Conn *c = lookup(op->owner);
        if (c && !c->replying && !emit(2, op->owner, op->token, status ? 502 : 200, "", 0)) close_conn(c);
        detach_op(op);
    }
    free(op); s.ops--;
}
bool r_get(int64_t id, int32_t token, int32_t port, Bytes path) {
    return r_get_timeout(id, token, port, path, s.deadline_ms);
}
bool r_request_timeout(int64_t id, int64_t timeout_ms) {
    Conn *c = lookup(id);
    if (!c || c->replying || !c->dispatched || timeout_ms < 1 || timeout_ms > 60000) return false;
    return uv_timer_start(&c->deadline, deadline, (uint64_t)timeout_ms, 0) == 0;
}

bool r_work(int64_t id, int32_t token, int64_t delay_ms) {
    if (delay_ms < 0 || delay_ms > 1000 || s.work >= s.work_limit) return false;
    Op *op = new_op(id, token, WORK);
    if (!op) return false;
    op->delay = (uint64_t)delay_ms; op->work.data = op;
    s.work++;
    if (s.work > s.work_peak) s.work_peak = s.work;
    if (uv_queue_work(&s.loop, &op->work, work_cb, after_work)) {
        s.work--; detach_op(op); free(op); s.ops--; return false;
    }
    return true;
}
bool r_reply(int64_t id, int32_t status, Bytes body) {
    if (status < 200 || status > 599 || body.len < 0 || body.len > BODY_LIMIT) return false;
    return respond(lookup(id), status, (const char *)body.data, (size_t)body.len) != 0;
}
bool r_no_store(int64_t id) { Conn *c = lookup(id); if (!c || c->replying) return false; c->no_store = 1; return true; }
bool r_reply_type(int64_t id, int32_t status, int32_t mime, Bytes body) {
    if (status < 200 || status > 599 || body.len < 0 || (uint64_t)body.len > response_limit(mime)) return false;
    return respond_as(lookup(id), status, (const char *)body.data, (size_t)body.len, mime) != 0;
}
int64_t r_now(void) { uv_update_time(&s.loop); return (int64_t)uv_now(&s.loop); }
bool r_cancel(int64_t id, int32_t token) {
    Conn *c = lookup(id);
    if (!c) return false;
    for (int i = 0; i < OPS_PER_CONNECTION; i++) {
        Op *op = c->ops[i];
        if (op && op->token == token) { s.cancelled++; close_op(op); return true; }
    }
    return false;
}
bool task_start(int32_t generation, int32_t slot, Bytes path) {
    if (!s.current || generation < 1 || generation > 1000000000 || slot < 0 || slot > 1) return false;
    return r_get(s.current->id, generation * 2 + slot, s.port, path);
}
void task_cancel(void) {
    Conn *c = s.current ? lookup(s.current->id) : NULL;
    if (c) cancel_tasks(c);
}
bool graph_start(int32_t scope, int32_t epoch, int32_t node, Bytes path) {
    if (!s.current || scope < 1 || scope > 15 || epoch < 1 || epoch > 1000000 || node < 0 || node > 7) return false;
    int32_t token = scope * 134217728 + epoch * 8 + node;
    if (!r_get(s.current->id, token, s.port, path)) return false;
    Conn *c = lookup(s.current->id);
    if (!c) return false;
    for (int i = 0; i < OPS_PER_CONNECTION; i++) if (c->ops[i] && c->ops[i]->token == token) c->ops[i]->scope = scope;
    return true;
}
void graph_cancel(int32_t scope) {
    Conn *c = s.current ? lookup(s.current->id) : NULL;
    if (!c) return;
    for (int i = 0; i < OPS_PER_CONNECTION; i++) {
        Op *op = c->ops[i];
        if (op && op->scope == scope) { s.cancelled++; close_op(op); }
    }
}
static void shutdown_cb(uv_signal_t *signal, int signum) {
    (void)signal; (void)signum;
    if (s.stopping) return;
    s.stopping = 1;
    uv_close((uv_handle_t *)&s.listener, NULL);
    uv_signal_stop(&s.term); uv_signal_stop(&s.intr);
    uv_close((uv_handle_t *)&s.term, NULL); uv_close((uv_handle_t *)&s.intr, NULL);
    for (int i = 0; i < SLOTS; i++) if (s.slots[i]) close_conn(s.slots[i]);
}
static int32_t start_error(const char *stage, int code) {
    fprintf(stderr, "reactor startup %s: %s (%d)\n", stage, uv_strerror(code), code);
    return code;
}
int32_t r_start(int32_t port, int32_t capacity, int64_t deadline_ms, int32_t work_limit) {
    if (port < 1 || port > 65535 || capacity < 1 || capacity > SLOTS || deadline_ms < 1 || work_limit < 1) return -1;
    /* A disconnected peer is an I/O failure, not a process termination.
       libuv/write callbacks retain responsibility for retiring the request. */
    if (signal(SIGPIPE, SIG_IGN) == SIG_ERR)
        return start_error("SIGPIPE handling", uv_translate_sys_error(errno));
    s.capacity = capacity; s.deadline_ms = deadline_ms; s.work_limit = work_limit; s.port = port;
    int rc = uv_loop_init(&s.loop);
    if (rc) return start_error("loop initialization", rc);
    rc = uv_tcp_init(&s.loop, &s.listener);
    if (rc) return start_error("TCP initialization", rc);
    struct sockaddr_in addr;
    rc = uv_ip4_addr("127.0.0.1", port, &addr);
    if (rc) return start_error("address parsing", rc);
    rc = uv_tcp_bind(&s.listener, (const struct sockaddr *)&addr, 0);
    if (rc) return start_error("TCP bind", rc);
    rc = uv_listen((uv_stream_t *)&s.listener, 4096, connected);
    if (rc) return start_error("TCP listen", rc);
    rc = uv_signal_init(&s.loop, &s.term);
    if (!rc) rc = uv_signal_init(&s.loop, &s.intr);
    if (rc) return start_error("signal initialization", rc);
    uv_signal_start(&s.term, shutdown_cb, SIGTERM);
    uv_signal_start(&s.intr, shutdown_cb, SIGINT);
    return 0;
}
int32_t r_next(void) {
    free(s.current); s.current = NULL;
    for (;;) {
        if (s.events_since_poll >= 64) {
            uv_run(&s.loop, UV_RUN_NOWAIT);
            s.events_since_poll = 0;
        }
        if (s.head) {
            Event *e = s.head;
            s.head = e->next; if (!s.head) s.tail = NULL;
            s.events--; s.event_bytes -= e->len;
            if (e->kind != 3 && e->kind != 4 && (!lookup(e->id) || lookup(e->id)->replying)) { free(e); continue; }
            s.current = e; s.events_since_poll++; return e->kind;
        }
        if (!uv_run(&s.loop, UV_RUN_ONCE)) {
            if (s.head) continue;
            return 0;
        }
    }
}
int64_t r_id(void) { return s.current->id; }
// Stable request epoch for development metadata snapshots; safe before startup.
int64_t r_request_epoch(void) { return s.current ? s.current->id : 0; }
int32_t r_token(void) { return s.current->token; }
int32_t r_status(void) { return s.current->status; }
bool r_request_body(int64_t id, gs_rref out) {
    Conn *c = lookup(id);
    if (!c || (!c->rpc && !c->auth) || !c->dispatched) return false;
    gs_bld_append(out, c->input + c->body_start, c->body_len); return true;
}
bool r_request_method(int64_t id, gs_rref out) {
    Conn *c = lookup(id);
    if (!c || !c->dispatched) return false;
    gs_bld_append(out, c->method, strlen(c->method)); return true;
}
bool r_request_alive(int64_t id) {
    Conn *c = lookup(id);
    return c && c->dispatched && !c->closing && !c->replying;
}
bool r_request_headers_valid(int64_t id) {
    Conn *c = lookup(id); if (!c || !c->dispatched) return false;
    const char *names[] = {"Host", "Origin", "Cookie", "Sec-Fetch-Site"};
    for (size_t i = 0; i < sizeof names / sizeof names[0]; i++) {
        const char *v = NULL; size_t n = 0;
        if (request_field(c->input, c->body_start, names[i], &v, &n) < 0) return false;
    }
    return true;
}
bool r_request_header(int64_t id, Bytes name, gs_rref out) {
    Conn *c = lookup(id); const char *value = NULL; size_t size = 0;
    if (!c || !c->dispatched || !name.data || name.len < 1 || name.len > 64) return false;
    char key[65]; memcpy(key, name.data, (size_t)name.len); key[name.len] = 0;
    if (request_field(c->input, c->body_start, key, &value, &size) != 1) return false;
    gs_bld_append(out, value, size); return true;
}
bool r_reply_cookie(int64_t id, int32_t status, Bytes body, Bytes cookie) {
    Conn *c = lookup(id);
    if (!c || (!c->auth && !c->rpc) || !cookie.data || cookie.len != 78 || body.len < 0 || body.len > BODY_LIMIT || (body.len && !body.data)) return false;
    char value[257]; memcpy(value, cookie.data, (size_t)cookie.len); value[cookie.len] = 0;
    return respond_cookie(c, status, (const char *)body.data, (size_t)body.len, 0, value) != 0;
}
bool r_reply_clear_cookie(int64_t id, int32_t status, Bytes body) {
    Conn *c = lookup(id); if (!c || (!c->auth && !c->rpc) || body.len < 0 || body.len > BODY_LIMIT || (body.len && !body.data)) return false;
    return respond_cookie(c, status, (const char *)body.data, (size_t)body.len, 0,
        "gandr_session=") != 0;
}
void r_data(gs_rref out) { gs_bld_append(out, s.current->data, s.current->len); }
void r_stats(gs_rref out) {
    char buf[1024];
    int n = snprintf(buf, sizeof buf,
        "{\"loop_threads\":1,\"active_connections\":%d,\"peak_connections\":%d,"
        "\"active_ops\":%d,\"blocking_inflight\":%d,\"blocking_peak\":%d,\"blocking_limit\":%d,"
        "\"accepted\":%" PRId64 ",\"responses\":%" PRId64 ",\"rejected\":%" PRId64 ","
        "\"timeouts\":%" PRId64 ",\"idle_timeouts\":%" PRId64 ",\"cancelled_ops\":%" PRId64 ",\"dropped_events\":%" PRId64 ","
        "\"queued_events\":%d,\"event_peak\":%d,\"output_bytes\":%zu,\"libuv\":\"%s\"}",
        s.active, s.peak, s.ops, s.work, s.work_peak, s.work_limit, s.accepted, s.completed,
        s.rejected, s.timed_out, s.idle_timed_out, s.cancelled, s.dropped, s.events, s.event_peak, s.output_bytes, uv_version_string());
    gs_bld_append(out, buf, (size_t)n);
}
int32_t r_finish(void) {
    free(s.current); s.current = NULL;
    return uv_loop_close(&s.loop);
}
