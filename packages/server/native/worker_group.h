#ifndef GANDR_WORKER_GROUP_H
#define GANDR_WORKER_GROUP_H

#include <stdint.h>
#include <stdbool.h>
#include <uv.h>

/* A native-only ingress broker.  It owns accepted descriptors until the
 * worker's attach callback returns true.  It never calls into Goose itself. */
typedef int64_t GandrWorkerGroupId;

typedef bool (*GandrWorkerAttachFn)(void *worker_context, int fd,
                                    uint32_t worker_index);
typedef void (*GandrWorkerStopFn)(void *worker_context,
                                  uint32_t worker_index);

/* Create and bind a bounded ingress listener.  The worker quotas are derived
 * exactly from total_capacity: the first remainder workers receive one extra
 * slot.  Returns a positive monotonic handle or a negative UV error. */
GandrWorkerGroupId gandr_worker_group_create(int port, uint32_t worker_count,
                                             uint32_t total_capacity);

/* Run only on the creating/root thread.  The loop exits after stop closes the
 * listener and all queued descriptors have been discarded. */
int gandr_worker_group_run(GandrWorkerGroupId id);
int gandr_worker_group_stop(GandrWorkerGroupId id);
int gandr_worker_group_destroy(GandrWorkerGroupId id);

int gandr_worker_group_worker_port(GandrWorkerGroupId id, uint32_t worker);
int gandr_worker_group_worker_capacity(GandrWorkerGroupId id, uint32_t worker);

/* join is called by the worker owner thread after its uv_loop is initialized.
 * The callback is always invoked on that loop's thread. */
int gandr_worker_group_join(GandrWorkerGroupId id, uint32_t worker,
                            uv_loop_t *loop, void *worker_context,
                            GandrWorkerAttachFn attach,
                            GandrWorkerStopFn stop);

/* detach is called on the joined worker's loop thread.  It rejects new work,
 * closes the async handle and closes/releases every descriptor still queued. */
int gandr_worker_group_detach(GandrWorkerGroupId id, uint32_t worker);

/* leave is called after the worker loop has drained and the async close
 * callback has run.  The group cannot be destroyed until every joined worker
 * has left. */
int gandr_worker_group_leave(GandrWorkerGroupId id, uint32_t worker);

/* Release one reservation after the adopted connection closes, or after the
 * attach callback declines the descriptor.  This must be called exactly once
 * for every callback that returned true. */
int gandr_worker_group_release(GandrWorkerGroupId id, uint32_t worker);

#endif
