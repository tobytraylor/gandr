#include <stddef.h>
#include <stdint.h>
#include "brotli/encode.h"

/* Bounded one-shot adapter for the first FTLC integration control. */
int gandr_brotli_compress(const uint8_t *input, size_t input_size,
                          uint8_t *output, size_t output_capacity,
                          size_t *written) {
    if (!written || (!input && input_size) || (!output && output_capacity)) return 0;
    size_t n = output_capacity;
    if (!BrotliEncoderCompress(4, 18, BROTLI_MODE_GENERIC,
                               input_size, input, &n, output)) return 0;
    *written = n;
    return 1;
}
