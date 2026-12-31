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

#define GANDR_CODEC_OWNER_BUDGET ((size_t)16u * 1024u * 1024u)
#define GANDR_CODEC_LOCAL_BUDGET  ((size_t)2u * 1024u * 1024u)
#define GANDR_CODEC_MAX_LIVE 64u

typedef struct GandrCodec GandrCodec;
typedef struct GandrCodecOwner GandrCodecOwner;

typedef struct GandrCodecAllocHeader {
  size_t size;
  max_align_t alignment;
} GandrCodecAllocHeader;

typedef struct GandrCodecAllocContext {
  size_t used;
  GandrCodecOwner *owner;
} GandrCodecAllocContext;

struct GandrCodec {
  int kind;
  BrotliEncoderState *brotli;
  GandrCodecAllocContext allocation;
};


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

/* Each transport owns its loader references, counters and encoder budget.
 * No loader mutation or allocation accounting is shared between loop threads. */
struct GandrCodecOwner {
  size_t used, budget;
  unsigned live, max_live;
  int attempted;
  void *common_handle, *encoder_handle;
  gandr_brotli_create_fn create;
  gandr_brotli_destroy_fn destroy;
  gandr_brotli_set_parameter_fn set_parameter;
  gandr_brotli_compress_stream_fn compress_stream;
  gandr_brotli_is_finished_fn is_finished;
  gandr_brotli_has_more_output_fn has_more_output;
  gandr_brotli_version_fn version;
};
static void gandr_codec_owner_init(GandrCodecOwner *owner) {
  memset(owner, 0, sizeof *owner);
  owner->budget = GANDR_CODEC_OWNER_BUDGET;
  owner->max_live = GANDR_CODEC_MAX_LIVE;
}

static void *gandr_codec_load_symbol(void *handle, const char *name) {
  return handle == NULL ? NULL : dlsym(handle, name);
}

static int gandr_codec_load_brotli(GandrCodecOwner *owner) {
#if defined(GANDR_STATIC_BROTLI)
  if (owner->attempted)
    return owner->encoder_handle != NULL && owner->create != NULL;
  owner->attempted = 1;
  owner->create = &BrotliEncoderCreateInstance;
  owner->destroy = &BrotliEncoderDestroyInstance;
  owner->set_parameter = &BrotliEncoderSetParameter;
  owner->compress_stream = &BrotliEncoderCompressStream;
  owner->is_finished = &BrotliEncoderIsFinished;
  owner->has_more_output = &BrotliEncoderHasMoreOutput;
  owner->version = &BrotliEncoderVersion;
  if ((owner->version() >> 24) != 1u)
    return 0;
  /* A non-null sentinel records that this branch has no shared object. */
  owner->encoder_handle = (void *)(uintptr_t)1u;
  return 1;
#else
  if (owner->attempted)
    return owner->encoder_handle != NULL && owner->create != NULL;
  owner->attempted = 1;

  owner->common_handle = dlopen("libbrotlicommon.so.1", RTLD_NOW | RTLD_LOCAL);
  if (owner->common_handle == NULL)
    owner->common_handle = dlopen("libbrotlicommon.so", RTLD_NOW | RTLD_LOCAL);
  if (owner->common_handle == NULL)
    return 0;

  owner->encoder_handle = dlopen("libbrotlienc.so.1", RTLD_NOW | RTLD_LOCAL);
  if (owner->encoder_handle == NULL)
    owner->encoder_handle = dlopen("libbrotlienc.so", RTLD_NOW | RTLD_LOCAL);
  if (owner->encoder_handle == NULL) {
    dlclose(owner->common_handle);
    owner->common_handle = NULL;
    return 0;
  }

  owner->create = (gandr_brotli_create_fn)gandr_codec_load_symbol(
      owner->encoder_handle, "BrotliEncoderCreateInstance");
  owner->destroy = (gandr_brotli_destroy_fn)gandr_codec_load_symbol(
      owner->encoder_handle, "BrotliEncoderDestroyInstance");
  owner->set_parameter = (gandr_brotli_set_parameter_fn)gandr_codec_load_symbol(
      owner->encoder_handle, "BrotliEncoderSetParameter");
  owner->compress_stream = (gandr_brotli_compress_stream_fn)
      gandr_codec_load_symbol(owner->encoder_handle, "BrotliEncoderCompressStream");
  owner->is_finished = (gandr_brotli_is_finished_fn)gandr_codec_load_symbol(
      owner->encoder_handle, "BrotliEncoderIsFinished");
  owner->has_more_output = (gandr_brotli_has_more_output_fn)
      gandr_codec_load_symbol(owner->encoder_handle, "BrotliEncoderHasMoreOutput");
  owner->version = (gandr_brotli_version_fn)gandr_codec_load_symbol(
      owner->encoder_handle, "BrotliEncoderVersion");

  if (owner->create == NULL || owner->destroy == NULL ||
      owner->set_parameter == NULL || owner->compress_stream == NULL ||
      owner->is_finished == NULL || owner->has_more_output == NULL ||
      owner->version == NULL || (owner->version() >> 24) != 1u) {
    dlclose(owner->encoder_handle);
    dlclose(owner->common_handle);
    owner->encoder_handle = NULL;
    owner->common_handle = NULL;
    owner->create = NULL;
    owner->destroy = NULL;
    owner->set_parameter = NULL;
    owner->compress_stream = NULL;
    owner->is_finished = NULL;
    owner->has_more_output = NULL;
    owner->version = NULL;
    return 0;
  }
  return 1;
#endif
}

/* Refuse unload while a connection still owns encoder state. */
static int gandr_codec_owner_release(GandrCodecOwner *owner) {
  if (owner->live || owner->used) return 0;
#if !defined(GANDR_STATIC_BROTLI)
  if (owner->encoder_handle) dlclose(owner->encoder_handle);
  if (owner->common_handle) dlclose(owner->common_handle);
#endif
  size_t budget = owner->budget;
  unsigned max_live = owner->max_live;
  memset(owner, 0, sizeof *owner);
  owner->budget = budget; owner->max_live = max_live;
  return 1;
}

static void *gandr_codec_alloc(void *opaque, size_t size) {
  GandrCodecAllocContext *context = (GandrCodecAllocContext *)opaque;
  GandrCodecOwner *owner = context == NULL ? NULL : context->owner;
  if (context == NULL || owner == NULL || size == 0 || size > GANDR_CODEC_LOCAL_BUDGET || size > owner->budget ||
      context->used > GANDR_CODEC_LOCAL_BUDGET - size ||
      owner->used > owner->budget - size)
    return NULL;

  if (size > SIZE_MAX - sizeof(GandrCodecAllocHeader))
    return NULL;
  size_t charged = sizeof(GandrCodecAllocHeader) + size;
  if (charged > GANDR_CODEC_LOCAL_BUDGET || charged > owner->budget ||
      context->used > GANDR_CODEC_LOCAL_BUDGET - charged ||
      owner->used > owner->budget - charged)
    return NULL;
  GandrCodecAllocHeader *header = (GandrCodecAllocHeader *)malloc(
      charged);
  if (header == NULL)
    return NULL;
  header->size = charged;
  context->used += charged;
  owner->used += charged;
  return (void *)(header + 1);
}

static void gandr_codec_free(void *opaque, void *address) {
  GandrCodecAllocContext *context = (GandrCodecAllocContext *)opaque;
  GandrCodecOwner *owner = context == NULL ? NULL : context->owner;
  if (address == NULL || context == NULL || owner == NULL)
    return;
  GandrCodecAllocHeader *header = ((GandrCodecAllocHeader *)address) - 1;
  size_t size = header->size;
  if (size <= context->used)
    context->used -= size;
  if (size <= owner->used)
    owner->used -= size;
  free(header);
}

static int gandr_codec_available(GandrCodecOwner *owner, int kind) {
  if (kind == GANDR_IDENTITY)
    return 1;
  if (kind != GANDR_BROTLI)
    return 0;
  return gandr_codec_load_brotli(owner);
}

static GandrCodec *gandr_codec_open(GandrCodecOwner *owner, int kind) {
  if (owner == NULL || !gandr_codec_available(owner, kind) || owner->live >= owner->max_live || sizeof(GandrCodec) > owner->budget ||
      owner->used > owner->budget - sizeof(GandrCodec))
    return NULL;
  GandrCodec *codec = (GandrCodec *)malloc(sizeof(GandrCodec));
  if (codec == NULL)
    return NULL;
  memset(codec, 0, sizeof(*codec));
  codec->kind = kind;
  codec->allocation.owner = owner;
  owner->used += sizeof(GandrCodec);
  ++owner->live;

  if (kind == GANDR_BROTLI) {
    codec->brotli = owner->create(gandr_codec_alloc, gandr_codec_free,
                                        &codec->allocation);
    if (codec->brotli == NULL ||
        !owner->set_parameter(codec->brotli, BROTLI_PARAM_QUALITY, 4) ||
        !owner->set_parameter(codec->brotli, BROTLI_PARAM_LGWIN, 18) ||
        !owner->set_parameter(codec->brotli, BROTLI_PARAM_MODE,
                                    BROTLI_MODE_TEXT)) {
      if (codec->brotli != NULL)
        owner->destroy(codec->brotli);
      if (owner->used >= sizeof(GandrCodec))
        owner->used -= sizeof(GandrCodec);
      --owner->live;
      free(codec);
      return NULL;
    }
  }
  return codec;
}

static int gandr_codec_write(GandrCodec *codec, const unsigned char *input,
                             size_t input_size, int finish, unsigned char *out,
                             size_t capacity, size_t *written) {
  GandrCodecOwner *owner = codec == NULL ? NULL : codec->allocation.owner;
  if (written != NULL)
    *written = 0;
  if (codec == NULL || owner == NULL || written == NULL || (input_size != 0 && input == NULL) ||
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
      owner->compress_stream == NULL)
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
    if (!owner->compress_stream(codec->brotli, operation, &available_in,
                                      &next_in, &available_out, &next_out,
                                      &total_out))
      return 0;
    if (finish) {
      if (owner->is_finished(codec->brotli))
        break;
    } else if (available_in == 0 &&
               !owner->has_more_output(codec->brotli)) {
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
  GandrCodecOwner *owner = codec->allocation.owner;
  if (codec->kind == GANDR_BROTLI && codec->brotli != NULL &&
      owner->destroy != NULL)
    owner->destroy(codec->brotli);
  if (codec->allocation.used <= owner->used)
    owner->used -= codec->allocation.used;
  if (owner->used >= sizeof(GandrCodec))
    owner->used -= sizeof(GandrCodec);
  if (owner->live != 0)
    --owner->live;
  free(codec);
}

#endif
