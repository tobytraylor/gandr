# libuv 1.48.0 / FTLC compatibility probe

This directory contains the pinned libuv 1.48.0 public headers and Linux C
source closure as data-only inputs. The archive SHA-256 is
`8c253adb0f800926a6cbd1c6576abae0bc8eb86a4f891049b72f9e5b7dc58f33`.
The upstream MIT license is retained in `LICENSE`.

## Source closure

The Linux build uses every C file listed in `core-source-files.txt` plus the
Linux platform files listed in `linux-unix-source-files.txt` (the latter list
is filtered to the upstream `src/unix` directory). The compile flags used for
the closure were:

```text
-std=gnu89 -O0 -fPIC -D_GNU_SOURCE -Iinclude -Isrc -Isrc/unix -pthread
```

The original GCC-only closure was retained as a historical baseline outside
this source-only recipe. The qualification result here is the direct FTLC
source path below.

## FTLC result

The initial direct FTLC compile of all 35 sources reported missing Linux UAPI
surface (`dup3`, `TIOCGPTN`, multicast source-group constants/types, `IFF_*`,
and `sockaddr_ll.sll_addr`). Standard feature macros alone did not expose
these declarations in FTLC's header model. Four extension-owned copies under
`src/ftlc/` explicitly include `uv-ftlc-compat.h`; the originals under
`src/unix/` remain unchanged. The shim supplies only the real Linux UAPI
constants/prototypes/layouts. `linux.c` uses the documented Linux
`sockaddr_ll` address offset because FTLC's header omits the named member.
Compile-time layout witnesses assert that `sll_halen` is at offset 11 and the
Linux address layout is at least 20 bytes before the offset-based copy.

With those compatibility sources, FTLC compiled and linked the full 35-source
closure plus `uv_tcp_control.c` directly, with no prebuilt objects, `-luv`, or
`-lpthread` input. The resulting executable ran the real TCP/epoll control and
printed `accepted=1`. The exact source/flag/replacement recipe is recorded in
`uv-ftlc-recipe.json`; compile and run logs are retained under the FTLC
project's `build-logs/libuv-direct-ftlc/` directory.

The earlier Goose extern probe remains a separate historical boundary check.
The successful C-source path does not rely on external archives or objects;
the compatibility shim only restores missing Linux declarations and layout
checks, while libuv retains its real epoll, pthread, networking, and timer
implementation.
