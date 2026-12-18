#include <stdint.h>
#include <uv.h>
static uv_loop_t loop;
static int64_t wakeups;
extern void db_async_use_loop(uv_loop_t *);
int32_t db_test_attach(void) { if (uv_loop_init(&loop)) return 0; db_async_use_loop(&loop); return 1; }
void r_host_wake(void) { wakeups++; }
int64_t db_test_wakeups(void) { return wakeups; }
void db_test_step(void) { uv_run(&loop, UV_RUN_ONCE); }
int32_t db_test_finish(void) { return uv_loop_close(&loop)==0; }
