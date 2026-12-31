#define _GNU_SOURCE
#include "../../packages/server/native/transport_context.h"

#include <assert.h>
#include <netinet/in.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <unistd.h>

typedef struct { const uint8_t *data; int64_t len; } Bytes;

extern int32_t r_start(int32_t, int32_t, int64_t, int32_t);
extern int32_t r_next(void);
extern int64_t r_id(void);
extern bool r_reply(int64_t, int32_t, Bytes);
extern int32_t r_finish(void);

typedef struct Worker Worker;
struct Worker {
    GandrTransport *context;
    Worker *peer;
    int port;
    pthread_t thread;
    _Atomic int ready;
    _Atomic int stop;
    _Atomic int failed;
    _Atomic int64_t first_id;
    _Atomic int stale_rejected;
};

static int request(int port) {
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    assert(fd >= 0);
    struct timeval timeout = {.tv_sec = 2, .tv_usec = 0};
    assert(setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, sizeof timeout) == 0);
    struct sockaddr_in addr = {0};
    addr.sin_family = AF_INET;
    addr.sin_port = htons((uint16_t)port);
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    assert(connect(fd, (struct sockaddr *)&addr, sizeof addr) == 0);
    static const char query[] =
        "GET /context-proof HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n";
    assert(write(fd, query, sizeof query - 1) == (ssize_t)(sizeof query - 1));
    char response[1024];
    size_t used = 0;
    for (;;) {
        ssize_t n = read(fd, response + used, sizeof response - 1 - used);
        if (n == 0) break;
        assert(n > 0);
        used += (size_t)n;
        assert(used < sizeof response - 1);
    }
    response[used] = 0;
    assert(strstr(response, "HTTP/1.1 200") != NULL);
    assert(strstr(response, "context-ok") != NULL);
    close(fd);
    return 0;
}

static void *serve(void *opaque) {
    Worker *worker = opaque;
    worker->context = r_context_create(0);
    if (!worker->context || r_context_bind(worker->context) != 0 ||
        r_context_is_current(worker->context) == 0 ||
        r_start(worker->port, 8, 1500, 1) != 0) {
        atomic_store(&worker->failed, 1);
        return NULL;
    }
    atomic_store(&worker->ready, 1);
    int64_t drain_id = 0;
    for (;;) {
        int32_t kind = r_next();
        if (kind == 0) {
            if (atomic_load(&worker->stop)) break;
            continue;
        }
        if (kind == 3 && r_id() == drain_id && drain_id) break;
        if (kind != 1) continue;
        int64_t id = r_id();
        int64_t old = atomic_load(&worker->first_id);
        if (old == 0) atomic_store(&worker->first_id, id);
        static const uint8_t body[] = "context-ok";
        if (worker->peer) {
            int64_t foreign = atomic_load(&worker->peer->first_id);
            if (foreign != 0 && !r_reply(foreign, 200, (Bytes){body, sizeof body - 1}))
                atomic_store(&worker->stale_rejected, 1);
        }
        if (!r_reply(id, 200, (Bytes){body, sizeof body - 1}))
            atomic_store(&worker->failed, 1);
        if (atomic_load(&worker->stop)) drain_id = id;
    }
    /* Stop, drain queued callbacks, finish the loop and destroy on its owner. */
    if (r_context_stop(worker->context) != 0) atomic_store(&worker->failed, 1);
    while (r_next() != 0) { }
    if (r_finish() != 0 || r_context_destroy(worker->context) != 0)
        atomic_store(&worker->failed, 1);
    return NULL;
}

static void wait_ready(Worker *worker) {
    for (int i = 0; i < 500 && !atomic_load(&worker->ready); ++i) usleep(10000);
    assert(atomic_load(&worker->ready));
}

int32_t transport_context_probe(void) {
    Worker workers[2] = {{.port = 5587}, {.port = 5588}};
    workers[0].peer = &workers[1];
    workers[1].peer = &workers[0];
    assert(pthread_create(&workers[0].thread, NULL, serve, &workers[0]) == 0);
    assert(pthread_create(&workers[1].thread, NULL, serve, &workers[1]) == 0);
    wait_ready(&workers[0]);
    wait_ready(&workers[1]);

    /* Context creation owns the creating thread; another thread cannot bind it. */
    assert(r_context_bind(workers[0].context) != 0);
    /* Destruction of a live context is denied, even from its owner peer. */
    assert(r_context_destroy(workers[0].context) != 0);

    request(5587); request(5588); request(5587); request(5588);
    assert(atomic_load(&workers[0].first_id) != 0);
    assert(atomic_load(&workers[1].first_id) != 0);
    assert(atomic_load(&workers[1].stale_rejected) == 1);

    atomic_store(&workers[0].stop, 1);
    request(5587); /* wake its loop so stop+drain can run */
    pthread_join(workers[0].thread, NULL);
    assert(!atomic_load(&workers[0].failed));
    request(5588); /* sibling remains functional after left shutdown */
    atomic_store(&workers[1].stop, 1);
    request(5588);
    pthread_join(workers[1].thread, NULL);
    assert(!atomic_load(&workers[1].failed));
    /* A full-feature lease is explicit, exclusive, and reusable after drain. */
    GandrTransport *a = r_context_create(R_CONTEXT_SHARED_PROVIDERS);
    GandrTransport *b = r_context_create(R_CONTEXT_SHARED_PROVIDERS);
    assert(a && b && r_context_bind(a) == 0);
    assert(r_start(5587, 8, 1500, 1) == 0);
    assert(r_context_destroy(a) != 0);
    assert(r_context_bind(b) == 0 && r_start(5588, 8, 1500, 1) != 0);
    assert(r_context_bind(a) == 0 && r_context_stop(a) == 0);
    while (r_next()) { }
    assert(r_finish() == 0 && r_context_destroy(a) == 0);
    assert(r_context_bind(b) == 0 && r_start(5588, 8, 1500, 1) == 0);
    assert(r_context_stop(b) == 0);
    while (r_next()) { }
    assert(r_finish() == 0);
    /* The same explicit owner may restart with a smaller table. Foreign/old
       request slots outside that table must reject before indexing it. */
    assert(r_start(5588, 1, 1500, 1) == 0);
    static const uint8_t stale[] = "stale";
    assert(!r_reply(atomic_load(&workers[0].first_id), 200, (Bytes){stale, sizeof stale - 1}));
    assert(r_context_stop(b) == 0);
    while (r_next()) { }
    assert(r_finish() == 0 && r_context_destroy(b) == 0);
    return 0;
}
