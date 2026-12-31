Brotli 1.1.0 source closure copied from the verified data-only archive
`/tmp/brotli-1.1.0.tar.gz`; one-shot quality=4, lgwin=18 adapter.

The closure contains the official `c/common`, `c/enc`, and public
`c/include/brotli` sources plus `gandr_brotli.c`. Build with the pinned FTLC:

```sh
ftlc -std=c11 -O0 -w \
  -Iextensions/gandr/native/compression/brotli/include \
  -Iextensions/gandr/native/compression/brotli/c \
  -Iextensions/gandr/native/compression/brotli/c/common \
  -Iextensions/gandr/native/compression/brotli/c/enc \
  extensions/gandr/native/compression/brotli/gandr_brotli.c \
  extensions/gandr/native/compression/brotli/c/common/*.c \
  extensions/gandr/native/compression/brotli/c/enc/*.c
```

The adapter returns status `0` on invalid pointers, failed capacity, or
encoder failure; it never exposes encoder state or borrows output.
