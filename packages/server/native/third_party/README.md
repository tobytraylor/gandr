# Native response codec sources

This isolated adapter vendors only the official Brotli 1.1.0 public C API
headers and MIT license. The implementation is loaded with `dlopen` at runtime;
this directory is not a package-install or build hook.

Upstream: https://github.com/google/brotli/tree/v1.1.0/c/include/brotli

The four headers are unchanged except for the mechanically equivalent include
form required by this vendored, include-path-free adapter: `<brotli/foo.h>` is
`"foo.h"` within the same directory. No implementation sources are vendored.

SHA-256 (pinned files):

```
encode.h          ee21de1fe3f724c94247340c9458c4c0ac78dafdf9759b85f1981897dfdfb086
port.h            d87dae6cce00aff76192a1db4fedc2a817967e14e652829349b8a75088f9e467
shared_dictionary.h 47c0d9c543e124c14e2062b2210036fe5745cd3199055810b762479515b60fed
types.h           96c9330e790aa6fe53f4cdd328d0a4b98e361b82913baa3219db73aadb11272c
LICENSE           3d180008e36922a4e8daec11c34c7af264fed5962d07924aea928c38e8663c94
```
