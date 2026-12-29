#ifndef GANDR_NATIVE_COMPRESSION_H
#define GANDR_NATIVE_COMPRESSION_H

/*
 * Small, optional native response codec adapter.
 *
 * Brotli is loaded at runtime so the server does not acquire a link-time
 * dependency or require the Brotli development package.  The caller owns the
 * output buffer; this adapter never grows an unbounded staging buffer.
 */

#include <dlfcn.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "third_party/brotli/c/include/brotli/encode.h"

#define GANDR_IDENTITY 0
#define GANDR_GZIP 1
#define GANDR_BROTLI 2
#define GANDR_DEFLATE 3

#define GANDR_CODEC_GLOBAL_BUDGET ((size_t)16u * 1024u * 1024u)
#define GANDR_CODEC_LOCAL_BUDGET  ((size_t)2u * 1024u * 1024u)
#define GANDR_CODEC_MAX_LIVE 64u

typedef struct GandrCodec GandrCodec;

typedef struct GandrCodecAllocHeader {
  size_t size;
  max_align_t alignment;
} GandrCodecAllocHeader;

typedef struct GandrCodecAllocContext {
  size_t used;
} GandrCodecAllocContext;

struct GandrCodec {
  int kind;
  BrotliEncoderState *brotli;
  GandrCodecAllocContext allocation;
};

static size_t gandr_codec_global_used;
static unsigned gandr_codec_live;
static int gandr_brotli_load_attempted;
static void *gandr_brotli_common_handle;
static void *gandr_brotli_encoder_handle;

typedef BrotliEncoderState *(*gandr_brotli_create_fn)(brotli_alloc_func,
                                                       brotli_free_func,
                                                       void *);
typedef void (*gandr_brotli_destroy_fn)(BrotliEncoderState *);
typedef BROTLI_BOOL (*gandr_brotli_set_parameter_fn)(BrotliEncoderState *,
                                                      BrotliEncoderParameter,
                                                      uint32_t);
typedef BROTLI_BOOL (*gandr_brotli_compress_stream_fn)(
    BrotliEncoderState *, BrotliEncoderOperation, size_t *, const uint8_t **,
    size_t *, uint8_t **, size_t *);
typedef BROTLI_BOOL (*gandr_brotli_is_finished_fn)(BrotliEncoderState *);
typedef BROTLI_BOOL (*gandr_brotli_has_more_output_fn)(BrotliEncoderState *);
typedef uint32_t (*gandr_brotli_version_fn)(void);

static gandr_brotli_create_fn gandr_brotli_create;
static gandr_brotli_destroy_fn gandr_brotli_destroy;
static gandr_brotli_set_parameter_fn gandr_brotli_set_parameter;
static gandr_brotli_compress_stream_fn gandr_brotli_compress_stream;
static gandr_brotli_is_finished_fn gandr_brotli_is_finished;
static gandr_brotli_has_more_output_fn gandr_brotli_has_more_output;
static gandr_brotli_version_fn gandr_brotli_version;

static void *gandr_codec_load_symbol(void *handle, const char *name) {
  return handle == NULL ? NULL : dlsym(handle, name);
}

static int gandr_codec_load_brotli(void) {
#if defined(GANDR_STATIC_BROTLI)
  if (gandr_brotli_load_attempted)
    return gandr_brotli_encoder_handle != NULL && gandr_brotli_create != NULL;
  gandr_brotli_load_attempted = 1;
  gandr_brotli_create = &BrotliEncoderCreateInstance;
  gandr_brotli_destroy = &BrotliEncoderDestroyInstance;
  gandr_brotli_set_parameter = &BrotliEncoderSetParameter;
  gandr_brotli_compress_stream = &BrotliEncoderCompressStream;
  gandr_brotli_is_finished = &BrotliEncoderIsFinished;
  gandr_brotli_has_more_output = &BrotliEncoderHasMoreOutput;
  gandr_brotli_version = &BrotliEncoderVersion;
  if ((gandr_brotli_version() >> 24) != 1u)
    return 0;
  /* A non-null sentinel records that this branch has no shared object. */
  gandr_brotli_encoder_handle = (void *)(uintptr_t)1u;
  return 1;
#else
  if (gandr_brotli_load_attempted)
    return gandr_brotli_encoder_handle != NULL && gandr_brotli_create != NULL;
  gandr_brotli_load_attempted = 1;

  gandr_brotli_common_handle = dlopen("libbrotlicommon.so.1", RTLD_NOW | RTLD_LOCAL);
  if (gandr_brotli_common_handle == NULL)
    gandr_brotli_common_handle = dlopen("libbrotlicommon.so", RTLD_NOW | RTLD_LOCAL);
  if (gandr_brotli_common_handle == NULL)
    return 0;

  gandr_brotli_encoder_handle = dlopen("libbrotlienc.so.1", RTLD_NOW | RTLD_LOCAL);
  if (gandr_brotli_encoder_handle == NULL)
    gandr_brotli_encoder_handle = dlopen("libbrotlienc.so", RTLD_NOW | RTLD_LOCAL);
  if (gandr_brotli_encoder_handle == NULL) {
    dlclose(gandr_brotli_common_handle);
    gandr_brotli_common_handle = NULL;
    return 0;
  }

  gandr_brotli_create = (gandr_brotli_create_fn)gandr_codec_load_symbol(
      gandr_brotli_encoder_handle, "BrotliEncoderCreateInstance");
  gandr_brotli_destroy = (gandr_brotli_destroy_fn)gandr_codec_load_symbol(
      gandr_brotli_encoder_handle, "BrotliEncoderDestroyInstance");
  gandr_brotli_set_parameter = (gandr_brotli_set_parameter_fn)gandr_codec_load_symbol(
      gandr_brotli_encoder_handle, "BrotliEncoderSetParameter");
  gandr_brotli_compress_stream = (gandr_brotli_compress_stream_fn)
      gandr_codec_load_symbol(gandr_brotli_encoder_handle, "BrotliEncoderCompressStream");
  gandr_brotli_is_finished = (gandr_brotli_is_finished_fn)gandr_codec_load_symbol(
      gandr_brotli_encoder_handle, "BrotliEncoderIsFinished");
  gandr_brotli_has_more_output = (gandr_brotli_has_more_output_fn)
      gandr_codec_load_symbol(gandr_brotli_encoder_handle, "BrotliEncoderHasMoreOutput");
  gandr_brotli_version = (gandr_brotli_version_fn)gandr_codec_load_symbol(
      gandr_brotli_encoder_handle, "BrotliEncoderVersion");

  if (gandr_brotli_create == NULL || gandr_brotli_destroy == NULL ||
      gandr_brotli_set_parameter == NULL || gandr_brotli_compress_stream == NULL ||
      gandr_brotli_is_finished == NULL || gandr_brotli_has_more_output == NULL ||
      gandr_brotli_version == NULL || (gandr_brotli_version() >> 24) != 1u) {
    dlclose(gandr_brotli_encoder_handle);
    dlclose(gandr_brotli_common_handle);
    gandr_brotli_encoder_handle = NULL;
    gandr_brotli_common_handle = NULL;
    gandr_brotli_create = NULL;
    gandr_brotli_destroy = NULL;
    gandr_brotli_set_parameter = NULL;
    gandr_brotli_compress_stream = NULL;
    gandr_brotli_is_finished = NULL;
    gandr_brotli_has_more_output = NULL;
    gandr_brotli_version = NULL;
    return 0;
  }
  return 1;
#endif
}

static void *gandr_codec_alloc(void *opaque, size_t size) {
  GandrCodecAllocContext *context = (GandrCodecAllocContext *)opaque;
  if (context == NULL || size == 0 || size > GANDR_CODEC_LOCAL_BUDGET ||
      context->used > GANDR_CODEC_LOCAL_BUDGET - size ||
      gandr_codec_global_used > GANDR_CODEC_GLOBAL_BUDGET - size)
    return NULL;

  if (size > SIZE_MAX - sizeof(GandrCodecAllocHeader))
    return NULL;
  size_t charged = sizeof(GandrCodecAllocHeader) + size;
  if (charged > GANDR_CODEC_LOCAL_BUDGET ||
      context->used > GANDR_CODEC_LOCAL_BUDGET - charged ||
      gandr_codec_global_used > GANDR_CODEC_GLOBAL_BUDGET - charged)
    return NULL;
  GandrCodecAllocHeader *header = (GandrCodecAllocHeader *)malloc(
      charged);
  if (header == NULL)
    return NULL;
  header->size = charged;
  context->used += charged;
  gandr_codec_global_used += charged;
  return (void *)(header + 1);
}

static void gandr_codec_free(void *opaque, void *address) {
  GandrCodecAllocContext *context = (GandrCodecAllocContext *)opaque;
  if (address == NULL || context == NULL)
    return;
  GandrCodecAllocHeader *header = ((GandrCodecAllocHeader *)address) - 1;
  size_t size = header->size;
  if (size <= context->used)
    context->used -= size;
  if (size <= gandr_codec_global_used)
    gandr_codec_global_used -= size;
  free(header);
}

static int gandr_codec_available(int kind) {
  if (kind == GANDR_IDENTITY)
    return 1;
  if (kind != GANDR_BROTLI)
    return 0;
  return gandr_codec_load_brotli();
}

static GandrCodec *gandr_codec_open(int kind) {
  if (!gandr_codec_available(kind) || gandr_codec_live >= GANDR_CODEC_MAX_LIVE ||
      gandr_codec_global_used > GANDR_CODEC_GLOBAL_BUDGET - sizeof(GandrCodec))
    return NULL;
  GandrCodec *codec = (GandrCodec *)malloc(sizeof(GandrCodec));
  if (codec == NULL)
    return NULL;
  memset(codec, 0, sizeof(*codec));
  codec->kind = kind;
  gandr_codec_global_used += sizeof(GandrCodec);
  ++gandr_codec_live;

  if (kind == GANDR_BROTLI) {
    codec->brotli = gandr_brotli_create(gandr_codec_alloc, gandr_codec_free,
                                        &codec->allocation);
    if (codec->brotli == NULL ||
        !gandr_brotli_set_parameter(codec->brotli, BROTLI_PARAM_QUALITY, 4) ||
        !gandr_brotli_set_parameter(codec->brotli, BROTLI_PARAM_LGWIN, 18) ||
        !gandr_brotli_set_parameter(codec->brotli, BROTLI_PARAM_MODE,
                                    BROTLI_MODE_TEXT)) {
      if (codec->brotli != NULL)
        gandr_brotli_destroy(codec->brotli);
      if (gandr_codec_global_used >= sizeof(GandrCodec))
        gandr_codec_global_used -= sizeof(GandrCodec);
      --gandr_codec_live;
      free(codec);
      return NULL;
    }
  }
  return codec;
}

static int gandr_codec_write(GandrCodec *codec, const unsigned char *input,
                             size_t input_size, int finish, unsigned char *out,
                             size_t capacity, size_t *written) {
  if (written != NULL)
    *written = 0;
  if (codec == NULL || written == NULL || (input_size != 0 && input == NULL) ||
      (capacity != 0 && out == NULL) || finish < 0 || finish > 1)
    return 0;
  if (codec->kind == GANDR_IDENTITY) {
    if (input_size > capacity)
      return 0;
    if (input_size != 0)
      memcpy(out, input, input_size);
    *written = input_size;
    return 1;
  }
  if (codec->kind != GANDR_BROTLI || codec->brotli == NULL ||
      gandr_brotli_compress_stream == NULL)
    return 0;

  size_t available_in = input_size;
  const uint8_t *next_in = (const uint8_t *)input;
  size_t available_out = capacity;
  uint8_t *next_out = (uint8_t *)out;
  size_t total_out = 0;
  BrotliEncoderOperation operation = finish ? BROTLI_OPERATION_FINISH
                                             : BROTLI_OPERATION_FLUSH;
  for (;;) {
    size_t before_in = available_in;
    size_t before_out = available_out;
    if (!gandr_brotli_compress_stream(codec->brotli, operation, &available_in,
                                      &next_in, &available_out, &next_out,
                                      &total_out))
      return 0;
    if (finish) {
      if (gandr_brotli_is_finished(codec->brotli))
        break;
    } else if (available_in == 0 &&
               !gandr_brotli_has_more_output(codec->brotli)) {
      break;
    }
    if (available_out == 0 ||
        (available_in == before_in && available_out == before_out))
      return 0;
  }
  (void)total_out;
  *written = capacity - available_out;
  return 1;
}

static void gandr_codec_close(GandrCodec *codec) {
  if (codec == NULL)
    return;
  if (codec->kind == GANDR_BROTLI && codec->brotli != NULL &&
      gandr_brotli_destroy != NULL)
    gandr_brotli_destroy(codec->brotli);
  if (codec->allocation.used <= gandr_codec_global_used)
    gandr_codec_global_used -= codec->allocation.used;
  if (gandr_codec_global_used >= sizeof(GandrCodec))
    gandr_codec_global_used -= sizeof(GandrCodec);
  if (gandr_codec_live != 0)
    --gandr_codec_live;
  free(codec);
}

#endif
