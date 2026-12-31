/* Per-module preamble: keep the Goose runtime lifecycle separate from the
   application and from any other embedded Goose module. */
#define goose_init gandr_gzip_runtime_init
#define goose_exit gandr_gzip_runtime_exit
#include "gzip_module.generated.c"
#undef goose_init
#undef goose_exit

typedef struct { const uint8_t *data; int64_t len; } GandrGzipSlice;
int64_t gandr_gzip_static_abi(void) { return gandr_gzip_abi(); }
int64_t gandr_gzip_static_slots(void) { return gandr_gzip_slots(); }
uint8_t gandr_gzip_static_open(int32_t a, int32_t b, int32_t c) {
  return gandr_gzip_open(a, b, c);
}
uint8_t gandr_gzip_static_write(int32_t a, GandrGzipSlice b) {
  sl_u8 input = {(uint8_t *)b.data, b.len};
  return gandr_gzip_write(a, input);
}
uint8_t gandr_gzip_static_flush(int32_t a) { return gandr_gzip_flush(a); }
uint8_t gandr_gzip_static_finish(int32_t a) { return gandr_gzip_finish(a); }
const uint8_t *gandr_gzip_static_output(int32_t a, int64_t *b) {
  return gandr_gzip_output(a, b);
}
void gandr_gzip_static_close(int32_t a) { gandr_gzip_close(a); }
