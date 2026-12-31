/* Test-only socket pressure; production gathering/uv_try_write stay unchanged. */
#define _GNU_SOURCE
#include <uv.h>
static int small_buffer_accept(uv_stream_t *listener, uv_stream_t *client) {
    int result = uv_accept(listener, client);
    if (result) return result;
    int size = 4096;
    return uv_send_buffer_size((uv_handle_t *)client, &size);
}
#define uv_accept small_buffer_accept
