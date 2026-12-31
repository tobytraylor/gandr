#define _GNU_SOURCE
#include "worker_group.h"

#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#ifndef UV_EALREADY
#define UV_EALREADY (-114)
#endif

#define GWG_GROUP_MAX 4u
#define GWG_WORKER_MAX 32u
#define GWG_WORKER_QUEUE_MAX 32u
#define GWG_GROUP_CAPACITY_MAX 8192u

typedef struct GandrWorker GandrWorker;
typedef struct GandrWorkerGroup GandrWorkerGroup;

typedef struct {
    int fd;
} PendingFd;

struct GandrWorker {
    GandrWorkerGroup *group;
    uint32_t index, capacity, reserved, queued;
    bool joined, available, stopping, async_closed;
    uv_loop_t *loop;
    uv_async_t async;
    void *context;
    GandrWorkerAttachFn attach;
    GandrWorkerStopFn stop;
    pthread_t owner_thread;
    PendingFd queue[GWG_WORKER_QUEUE_MAX];
};

struct GandrWorkerGroup {
    GandrWorkerGroupId id;
    pthread_t root_thread;
    pthread_mutex_t lock;
    uv_loop_t loop;
    uv_tcp_t listener;
    uv_signal_t term, intr;
    bool listener_initialized, term_initialized, intr_initialized;
    bool listener_closed, stopping, running;
    int port;
    uint32_t worker_count, total_capacity, next_worker;
    GandrWorker workers[GWG_WORKER_MAX];
};

static pthread_mutex_t gwg_registry_lock = PTHREAD_MUTEX_INITIALIZER;
static GandrWorkerGroup *gwg_registry[GWG_GROUP_MAX];
static uint64_t gwg_next_id = 1;

static GandrWorkerGroup *gwg_find_group_locked(GandrWorkerGroupId id) {
    for (uint32_t i = 0; i < GWG_GROUP_MAX; i++)
        if (gwg_registry[i] && gwg_registry[i]->id == id) return gwg_registry[i];
    return NULL;
}

static bool gwg_same_thread(pthread_t a) { return pthread_equal(a, pthread_self()) != 0; }

static void gwg_listener_closed(uv_handle_t *handle) {
    GandrWorkerGroup *group = handle->data;
    group->listener_closed = true;
}

static void gwg_signal(uv_signal_t *signal, int signum) {
    GandrWorkerGroup *group = signal->data;
    (void)signum;
    (void)gandr_worker_group_stop(group->id);
}

static void gwg_close_fd(int fd) { if (fd >= 0) (void)close(fd); }

static void gwg_free_handle(uv_handle_t *handle) { free(handle); }

static void gwg_async_closed(uv_handle_t *handle) {
    GandrWorker *worker = handle->data;
    worker->async_closed = true;
}

static void gwg_worker_drain(GandrWorker *worker) {
    GandrWorkerGroup *group = worker->group;
    uint32_t drained = 0;
    while (drained++ < GWG_WORKER_QUEUE_MAX) {
        PendingFd item;
        GandrWorkerAttachFn attach;
        void *context;
        pthread_mutex_lock(&group->lock);
        if (!worker->queued) {
            pthread_mutex_unlock(&group->lock);
            break;
        }
        item = worker->queue[0];
        memmove(worker->queue, worker->queue + 1,
                (worker->queued - 1u) * sizeof worker->queue[0]);
        worker->queued--;
        attach = worker->attach;
        context = worker->context;
        pthread_mutex_unlock(&group->lock);

        bool adopted = attach && attach(context, item.fd, worker->index);
        if (!adopted) {
            gwg_close_fd(item.fd);
            pthread_mutex_lock(&group->lock);
            if (worker->reserved) worker->reserved--;
            pthread_mutex_unlock(&group->lock);
        }
    }
    pthread_mutex_lock(&group->lock);
    if (worker->queued && worker->available && !worker->stopping && !group->stopping)
        (void)uv_async_send(&worker->async);
    pthread_mutex_unlock(&group->lock);
}

static void gwg_worker_async(uv_async_t *async) {
    GandrWorker *worker = async->data;
    GandrWorkerStopFn stop = NULL;
    void *context = NULL;
    bool stopping;
    pthread_mutex_lock(&worker->group->lock);
    stopping = worker->stopping || worker->group->stopping;
    if (stopping) { stop = worker->stop; context = worker->context; }
    pthread_mutex_unlock(&worker->group->lock);
    if (stopping) {
        if (stop) stop(context, worker->index);
        return;
    }
    gwg_worker_drain(worker);
}

static int gwg_duplicate_socket(uv_tcp_t *client) {
#ifdef _WIN32
    (void)client;
    return -ENOSYS;
#else
    uv_os_fd_t source;
    int rc = uv_fileno((const uv_handle_t *)client, &source);
    if (rc < 0) return rc;
    int fd = fcntl((int)source, F_DUPFD_CLOEXEC, 0);
    return fd < 0 ? -errno : fd;
#endif
}

static int gwg_select_worker_locked(GandrWorkerGroup *group) {
    for (uint32_t n = 0; n < group->worker_count; n++) {
        uint32_t index = (group->next_worker + n) % group->worker_count;
        GandrWorker *worker = &group->workers[index];
        if (worker->joined && worker->available &&
            worker->reserved < worker->capacity &&
            worker->queued < GWG_WORKER_QUEUE_MAX) {
            group->next_worker = (index + 1u) % group->worker_count;
            worker->reserved++;
            worker->queued++;
            return (int)index;
        }
    }
    return -1;
}

static void gwg_accepted(uv_stream_t *server, int status) {
    GandrWorkerGroup *group = server->data;
    if (status < 0) return;
    uv_tcp_t *client = calloc(1, sizeof *client);
    if (!client || uv_tcp_init(&group->loop, client) < 0) { free(client); return; }
    if (uv_accept(server, (uv_stream_t *)client) < 0) {
        uv_close((uv_handle_t *)client, gwg_free_handle);
        return;
    }
    int fd = gwg_duplicate_socket(client);
    uv_close((uv_handle_t *)client, gwg_free_handle);
    if (fd < 0) return;

    pthread_mutex_lock(&group->lock);
    int index = group->stopping ? -1 : gwg_select_worker_locked(group);
    if (index < 0) { pthread_mutex_unlock(&group->lock); gwg_close_fd(fd); return; }
    GandrWorker *worker = &group->workers[index];
    worker->queue[worker->queued - 1u].fd = fd;
    int rc = uv_async_send(&worker->async);
    if (rc < 0) {
        worker->queued--; worker->reserved--;
        pthread_mutex_unlock(&group->lock);
        gwg_close_fd(fd);
        return;
    }
    pthread_mutex_unlock(&group->lock);
}

GandrWorkerGroupId gandr_worker_group_create(int port, uint32_t workers,
                                             uint32_t capacity) {
#ifdef _WIN32
    (void)port; (void)workers; (void)capacity;
    return UV_ENOSYS;
#else
    if (port <= 0 || port > 65535 || workers == 0 || workers > GWG_WORKER_MAX || capacity == 0 ||
        capacity > GWG_GROUP_CAPACITY_MAX || workers > capacity) return UV_EINVAL;
    GandrWorkerGroup *group = calloc(1, sizeof *group);
    if (!group) return UV_ENOMEM;
    if (pthread_mutex_init(&group->lock, NULL) != 0) { free(group); return UV_ENOMEM; }
    group->root_thread = pthread_self();
    group->port = port;
    group->worker_count = workers;
    group->total_capacity = capacity;
    uint32_t base = capacity / workers, extra = capacity % workers;
    for (uint32_t i = 0; i < workers; i++) {
        group->workers[i].group = group;
        group->workers[i].index = i;
        group->workers[i].capacity = base + (i < extra ? 1u : 0u);
    }
    int rc = uv_loop_init(&group->loop);
    if (rc < 0) goto fail;
    rc = uv_tcp_init(&group->loop, &group->listener);
    if (rc < 0) goto fail_loop;
    group->listener_initialized = true;
    group->listener.data = group;
    struct sockaddr_in address;
    rc = uv_ip4_addr("127.0.0.1", port, &address);
    if (rc < 0 || (rc = uv_tcp_bind(&group->listener, (const struct sockaddr *)&address, 0)) < 0 ||
        (rc = uv_listen((uv_stream_t *)&group->listener, GWG_WORKER_QUEUE_MAX, gwg_accepted)) < 0) {
        uv_close((uv_handle_t *)&group->listener, gwg_listener_closed);
        uv_run(&group->loop, UV_RUN_DEFAULT);
        goto fail_loop;
    }
    group->listener_closed = false;
    rc = uv_signal_init(&group->loop, &group->term);
    if (rc < 0) goto fail_handles;
    group->term_initialized = true; group->term.data = group;
    rc = uv_signal_start(&group->term, gwg_signal, SIGTERM);
    if (rc < 0) goto fail_handles;
    rc = uv_signal_init(&group->loop, &group->intr);
    if (rc < 0) goto fail_handles;
    group->intr_initialized = true; group->intr.data = group;
    rc = uv_signal_start(&group->intr, gwg_signal, SIGINT);
    if (rc < 0) goto fail_handles;
    pthread_mutex_lock(&gwg_registry_lock);
    uint32_t slot = GWG_GROUP_MAX;
    for (uint32_t i = 0; i < GWG_GROUP_MAX; i++) if (!gwg_registry[i]) { slot = i; break; }
    if (slot == GWG_GROUP_MAX || gwg_next_id > INT64_MAX) {
        pthread_mutex_unlock(&gwg_registry_lock); rc = UV_ENOSPC; goto fail_handles;
    }
    group->id = (GandrWorkerGroupId)gwg_next_id++;
    gwg_registry[slot] = group;
    pthread_mutex_unlock(&gwg_registry_lock);
    return group->id;
fail_handles:
    if (group->intr_initialized) { uv_signal_stop(&group->intr); uv_close((uv_handle_t *)&group->intr, NULL); }
    if (group->term_initialized) { uv_signal_stop(&group->term); uv_close((uv_handle_t *)&group->term, NULL); }
    if (!uv_is_closing((uv_handle_t *)&group->listener)) uv_close((uv_handle_t *)&group->listener, gwg_listener_closed);
    uv_run(&group->loop, UV_RUN_DEFAULT);
fail_loop:
    (void)uv_loop_close(&group->loop);
fail:
    pthread_mutex_destroy(&group->lock); free(group); return rc < 0 ? rc : UV_EINVAL;
#endif
}

static GandrWorkerGroup *gwg_lookup(GandrWorkerGroupId id) {
    pthread_mutex_lock(&gwg_registry_lock);
    GandrWorkerGroup *group = gwg_find_group_locked(id);
    pthread_mutex_unlock(&gwg_registry_lock);
    return group;
}

int gandr_worker_group_join(GandrWorkerGroupId id, uint32_t index, uv_loop_t *loop,
                            void *context, GandrWorkerAttachFn attach,
                            GandrWorkerStopFn stop) {
    GandrWorkerGroup *group = gwg_lookup(id);
    if (!group || index >= group->worker_count || !loop || !attach) return UV_EINVAL;
    GandrWorker *worker = &group->workers[index];
    pthread_mutex_lock(&group->lock);
    if (worker->joined || group->stopping) { pthread_mutex_unlock(&group->lock); return UV_EBUSY; }
    worker->loop = loop; worker->owner_thread = pthread_self();
    worker->context = context; worker->attach = attach; worker->stop = stop;
    worker->available = true; worker->joined = true;
    int rc = uv_async_init(loop, &worker->async, gwg_worker_async);
    if (rc == 0) worker->async.data = worker;
    else { worker->joined = false; worker->available = false; }
    pthread_mutex_unlock(&group->lock);
    return rc;
}

int gandr_worker_group_run(GandrWorkerGroupId id) {
    GandrWorkerGroup *group = gwg_lookup(id);
    if (!group || !gwg_same_thread(group->root_thread)) return UV_EPERM;
    group->running = true;
    int rc = uv_run(&group->loop, UV_RUN_DEFAULT);
    group->running = false;
    return rc;
}

int gandr_worker_group_stop(GandrWorkerGroupId id) {
    GandrWorkerGroup *group = gwg_lookup(id);
    if (!group || !gwg_same_thread(group->root_thread)) return UV_EPERM;
    pthread_mutex_lock(&group->lock);
    if (group->stopping) { pthread_mutex_unlock(&group->lock); return 0; }
    group->stopping = true;
    for (uint32_t i = 0; i < group->worker_count; i++) {
        GandrWorker *worker = &group->workers[i];
        bool notify = worker->joined && !worker->stopping;
        worker->stopping = true; worker->available = false;
        while (worker->queued) { gwg_close_fd(worker->queue[--worker->queued].fd); if (worker->reserved) worker->reserved--; }
        /* detach marks stopping under this lock before closing on its owner
         * loop. Never inspect another thread's libuv handle flags here. */
        if (notify) (void)uv_async_send(&worker->async);
    }
    if (!uv_is_closing((uv_handle_t *)&group->listener)) uv_close((uv_handle_t *)&group->listener, gwg_listener_closed);
    if (group->term_initialized && !uv_is_closing((uv_handle_t *)&group->term)) {
        uv_signal_stop(&group->term); uv_close((uv_handle_t *)&group->term, NULL);
    }
    if (group->intr_initialized && !uv_is_closing((uv_handle_t *)&group->intr)) {
        uv_signal_stop(&group->intr); uv_close((uv_handle_t *)&group->intr, NULL);
    }
    pthread_mutex_unlock(&group->lock);
    return 0;
}

int gandr_worker_group_detach(GandrWorkerGroupId id, uint32_t index) {
    GandrWorkerGroup *group = gwg_lookup(id);
    if (!group || index >= group->worker_count) return UV_EINVAL;
    GandrWorker *worker = &group->workers[index];
    if (!gwg_same_thread(worker->owner_thread)) return UV_EPERM;
    pthread_mutex_lock(&group->lock);
    if (!worker->joined) { pthread_mutex_unlock(&group->lock); return UV_EINVAL; }
    worker->available = false; worker->stopping = true;
    while (worker->queued) { gwg_close_fd(worker->queue[--worker->queued].fd); if (worker->reserved) worker->reserved--; }
    bool close_async = !uv_is_closing((uv_handle_t *)&worker->async);
    pthread_mutex_unlock(&group->lock);
    if (close_async) uv_close((uv_handle_t *)&worker->async, gwg_async_closed);
    return 0;
}

int gandr_worker_group_leave(GandrWorkerGroupId id, uint32_t index) {
    GandrWorkerGroup *group = gwg_lookup(id);
    if (!group || index >= group->worker_count) return UV_EINVAL;
    GandrWorker *worker = &group->workers[index];
    if (!gwg_same_thread(worker->owner_thread)) return UV_EPERM;
    pthread_mutex_lock(&group->lock);
    if (!worker->joined || !worker->async_closed || worker->queued || worker->reserved) { pthread_mutex_unlock(&group->lock); return UV_EBUSY; }
    worker->joined = false; worker->available = false;
    pthread_mutex_unlock(&group->lock);
    return 0;
}

int gandr_worker_group_release(GandrWorkerGroupId id, uint32_t index) {
    GandrWorkerGroup *group = gwg_lookup(id);
    if (!group || index >= group->worker_count) return UV_EINVAL;
    if (!gwg_same_thread(group->workers[index].owner_thread)) return UV_EPERM;
    pthread_mutex_lock(&group->lock);
    GandrWorker *worker = &group->workers[index];
    if (!worker->reserved) { pthread_mutex_unlock(&group->lock); return UV_EALREADY; }
    worker->reserved--; pthread_mutex_unlock(&group->lock); return 0;
}

int gandr_worker_group_worker_port(GandrWorkerGroupId id, uint32_t index) {
    GandrWorkerGroup *group = gwg_lookup(id);
    return group && index < group->worker_count ? group->port : UV_EINVAL;
}

int gandr_worker_group_worker_capacity(GandrWorkerGroupId id, uint32_t index) {
    GandrWorkerGroup *group = gwg_lookup(id);
    return group && index < group->worker_count ? (int)group->workers[index].capacity : UV_EINVAL;
}

int gandr_worker_group_destroy(GandrWorkerGroupId id) {
    pthread_mutex_lock(&gwg_registry_lock);
    GandrWorkerGroup *group = gwg_find_group_locked(id);
    if (!group) { pthread_mutex_unlock(&gwg_registry_lock); return UV_EINVAL; }
    if (!gwg_same_thread(group->root_thread)) { pthread_mutex_unlock(&gwg_registry_lock); return UV_EPERM; }
    if (group->running || !group->stopping || !group->listener_closed) { pthread_mutex_unlock(&gwg_registry_lock); return UV_EBUSY; }
    pthread_mutex_lock(&group->lock);
    for (uint32_t i = 0; i < group->worker_count; i++) if (group->workers[i].joined) { pthread_mutex_unlock(&group->lock); pthread_mutex_unlock(&gwg_registry_lock); return UV_EBUSY; }
    pthread_mutex_unlock(&group->lock);
    int rc = uv_loop_close(&group->loop);
    if (rc < 0) { pthread_mutex_unlock(&gwg_registry_lock); return rc; }
    for (uint32_t i = 0; i < GWG_GROUP_MAX; i++) if (gwg_registry[i] == group) gwg_registry[i] = NULL;
    pthread_mutex_unlock(&gwg_registry_lock);
    pthread_mutex_destroy(&group->lock); free(group); return 0;
}
