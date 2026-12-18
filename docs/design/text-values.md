# Owned text and controls

B137–B140 extend the existing bounded async Text representation to writable
signals, read-only props, input/textarea events and owned async/server arguments.
The compiler and runtime remain Goose; JavaScript supplies generic DOM/UTF-8
capabilities. Source: examples/text and examples/apps/dashboard.

Canonical storage is src/runtime/tasks/owned_text.goose, re-exported by
async_values. Default models embed that canonical implementation; async models
use the shared task package. Each Text owns256 UTF-8 bytes with checked length
and zeroed tail. Equality compares live bytes. `.len` is byte length. String
assignment stages; invalid writes reject before transaction publication.
Default format14/owned-text-v1 and text controls format15/text-input-v1 require
matched bridges and validated images. No concatenation/general string library.

Static text/search/email/password inputs and textarea use value and onInput/currentTarget.value.
SSR escapes values and preserves textarea's leading newline; browser writes use
properties. Typed callbacks copy validated UTF-8 through a packed slice ABI;
selection, equal-write suppression and IME composition are handled by the generic
bridge. Unpaired UTF-16 and byte overflow reject without truncation. Retired
control events reject. Rejected user text can remain locally visible until the
next accepted edit or controlled write. Keyed/collection controls remain open.

Async arguments own a captured payload store across suspension and nested calls.
Pure helper returns and extern adapters retain previous bounds. V5 server
profiles frame ordered typed fields with strict byte-counted text and a384-byte
aggregate request bound. V4 scalar-only profiles stay separate. Neither endpoint
identity nor codec validation supplies authentication.

Verification: tests/text_values.py/.mjs native/Wasm/image/ASan/UBSan;
tests/text_cli.py compile/reject; tests/text_arguments.py/.mjs suspended argument
ownership, equality, malformed handles and aggregate bound; tests/text_browser.mjs
actual source/preview, Unicode, IME, selection, property equality and disposal;
tests/server_boundaries_browser.mjs strict real HTTP framing and editable lookup.
Receipts are checked against canonical source plans before verified publication.
Full suite and performance runs are deferred for this review increment.

Fixed request work buffers increased from256 to512 bytes to hold a384-byte v5
body plus its generated endpoint. This increases per-program fixed storage;
there is no reduced-runtime-memory claim. The twelve-job repeated remount test
and actual five-job dashboard client exercise bounded reuse. The dashboard
lifecycle harness uses one long-lived owner like the browser; completed success
and error restoration are verified separately through the actual client Wasm.
A redundant multi-owner fixture exhausted the compiler's activation stack and
was split along those lifetimes; that failed attempt is not passing evidence.
