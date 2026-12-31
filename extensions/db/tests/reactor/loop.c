#include <assert.h>
#include <stdint.h>
#include <uv.h>
static uv_loop_t loop;
static int64_t wakeups;
extern int db_async_bind_context(uv_loop_t *, void (*)(void *), void *);
extern int db_async_release_context(uv_loop_t *, void *);
extern int64_t db_async_busy(void);
int32_t r_context_is_current(void *context) { return context == &loop; }
static void wake(void *context) { assert(context == &loop); wakeups++; }
int32_t db_test_attach(void) {
    if (uv_loop_init(&loop)) return 0;
    assert(db_async_bind_context(&loop, wake, &loop));
    assert(db_async_bind_context(&loop, wake, &loop));
    int other;
    assert(!db_async_bind_context(&loop, wake, &other));
    return 1;
}
/* An explicitly bound completion must use its captured callback. */
void r_host_wake(void) { assert(0 && "ambient wake used after explicit binding"); }
int64_t db_test_wakeups(void) { return wakeups; }
void db_test_step(void) {
    if (db_async_busy()) assert(!db_async_release_context(&loop, &loop));
    uv_run(&loop, UV_RUN_ONCE);
}
int32_t db_test_finish(void) {
    assert(db_async_release_context(&loop, &loop));
    assert(db_async_release_context(&loop, &loop));
    return uv_loop_close(&loop) == 0;
}
