#define _GNU_SOURCE
#include <uv.h>
#include <stdbool.h>
extern bool gandr_stream_wake_attach(void *loop);
extern void gandr_stream_wake_close(void);
bool gandr_stream_wake_attach_default(void) { return gandr_stream_wake_attach(uv_default_loop()); }
void gandr_stream_wake_run_once(void) { uv_run(uv_default_loop(), UV_RUN_ONCE); }
bool gandr_stream_wake_loop_close(void) { uv_run(uv_default_loop(), UV_RUN_DEFAULT); return uv_loop_close(uv_default_loop()) == 0; }
