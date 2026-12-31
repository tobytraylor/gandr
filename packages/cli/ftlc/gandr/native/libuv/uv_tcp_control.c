#include <stdio.h>
#include <string.h>
#include <arpa/inet.h>
#include <uv.h>

static uv_loop_t loop;
static uv_tcp_t server;
static uv_tcp_t client;
static uv_tcp_t peer;
static uv_connect_t connect_request;
static int accepted;

static void close_client(uv_handle_t* handle) {
  if (!uv_is_closing(handle)) uv_close(handle, NULL);
}

static void on_connection(uv_stream_t* stream, int status) {
  struct sockaddr_storage address;
  int length = sizeof(address);
  if (status < 0 || uv_accept(stream, (uv_stream_t*) &peer) != 0) {
    close_client((uv_handle_t*) &peer);
    return;
  }
  accepted = 1;
  uv_tcp_getpeername(&peer, (struct sockaddr*) &address, &length);
  close_client((uv_handle_t*) &peer);
  close_client((uv_handle_t*) stream);
}

static void on_connected(uv_connect_t* request, int status) {
  if (status == 0) {
    /* The server callback owns close ordering after accept. */
    (void) request;
  } else {
    close_client((uv_handle_t*) request->handle);
    close_client((uv_handle_t*) &server);
  }
}

int main(void) {
  struct sockaddr_in address;
  int port;
  int result = uv_loop_init(&loop);
  if (result != 0) { fprintf(stderr, "loop: %s\n", uv_strerror(result)); return 2; }
  result = uv_tcp_init(&loop, &server);
  if (result != 0) { fprintf(stderr, "server: %s\n", uv_strerror(result)); return 2; }
  result = uv_tcp_init(&loop, &client);
  if (result != 0) { fprintf(stderr, "client: %s\n", uv_strerror(result)); return 2; }
  result = uv_tcp_init(&loop, &peer);
  if (result != 0) { fprintf(stderr, "peer: %s\n", uv_strerror(result)); return 2; }
  result = uv_ip4_addr("127.0.0.1", 0, &address);
  if (result != 0) { fprintf(stderr, "address: %s\n", uv_strerror(result)); return 2; }
  result = uv_tcp_bind(&server, (const struct sockaddr*) &address, 0);
  if (result != 0) { fprintf(stderr, "bind: %s\n", uv_strerror(result)); return 2; }
  result = uv_listen((uv_stream_t*) &server, 1, on_connection);
  if (result != 0) { fprintf(stderr, "listen: %s\n", uv_strerror(result)); return 2; }
  {
    struct sockaddr_storage bound;
    int length = sizeof(bound);
    if (uv_tcp_getsockname(&server, (struct sockaddr*) &bound, &length) != 0)
      return 3;
    port = ntohs(((struct sockaddr_in*) &bound)->sin_port);
  }
  if (uv_ip4_addr("127.0.0.1", port, &address) != 0 ||
      uv_tcp_connect(&connect_request, &client, (const struct sockaddr*) &address,
                     on_connected) != 0 || uv_run(&loop, UV_RUN_DEFAULT) != 0)
    return 4;
  uv_loop_close(&loop);
  printf("accepted=%d\n", accepted);
  return accepted ? 0 : 5;
}
