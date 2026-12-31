#include "../../packages/server/native/compression.h"
#include <assert.h>

int32_t brotli_owner_probe(void) {
    GandrCodecOwner a, b;
    gandr_codec_owner_init(&a); gandr_codec_owner_init(&b);
    a.budget = sizeof(GandrCodec) - 1;
    assert(gandr_codec_open(&a, GANDR_BROTLI) == NULL);
    assert(a.used == 0 && a.live == 0);
    a.budget = GANDR_CODEC_OWNER_BUDGET; b.max_live = 1;
    GandrCodec *first = gandr_codec_open(&a, GANDR_BROTLI);
    GandrCodec *second = gandr_codec_open(&b, GANDR_BROTLI);
    assert(first && second && a.live == 1 && b.live == 1);
    assert(!gandr_codec_owner_release(&a));
    assert(gandr_codec_open(&b, GANDR_BROTLI) == NULL);
    size_t sibling_bytes = b.used;
    gandr_codec_close(first);
    assert(a.used == 0 && a.live == 0 && b.used == sibling_bytes && b.live == 1);
    assert(gandr_codec_owner_release(&a));
    unsigned char output[1024]; size_t written = 0;
    assert(gandr_codec_write(second, (const unsigned char *)"sibling", 7, 1,
                            output, sizeof output, &written) && written > 0);
    gandr_codec_close(second);
    assert(b.used == 0 && b.live == 0 && gandr_codec_owner_release(&b));
    return 0;
}
