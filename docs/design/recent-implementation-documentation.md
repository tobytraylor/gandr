# Recent implementation documentation audit

Checked December 11, 2026 at Toby's request, before further async-component work.
This audits the recent implementation batches, including pre-reboot additions.

| Implemented slice | Real example / applicable preview | Learn / Reference coverage |
|---|---|---|
| Synchronous/nested flush scopes | /examples/flush-scopes → /solid/examples/flush | /docs/reference/flush; compile-checked actual source embedded |
| Typed checkbox events | /examples/checkbox → /solid/examples/checkbox | /docs/building/checkboxes; actual source embedded |
| Boolean props and fn(bool) forwarding | /examples/bool-callbacks → /solid/examples/bool-callbacks | /docs/reference/callbacks and /docs/reference/components; actual source embedded and compile-checked |
| Multiple static async components | /examples/static-components → /static-components | /docs/concepts/async, /docs/reference/components and /docs/concepts/ownership; page-owner limits explicit |
| Same-input and zero-argument refresh/retry | /examples/async-refresh → /refresh-async | /docs/concepts/async, /docs/reference/async and /docs/building/rendering; fire-and-forget limits explicit |
| Bounded event-stream delay | /examples/streams → /streams, actual runtime source | /docs/concepts/async and /docs/reference/async; explicit Goose library, not GSX/async-iterator lowering |
| Named static async call cycles | /examples/async-cycles, actual tests/async_cycles.py | /docs/reference/async and /docs/reference/compiler; code-only CLI check, not dynamic deadlock detection |
| Structured compiler diagnostics | /examples/diagnostics, actual tests/diagnostics.py | /docs/reference/compiler; fail-fast format, known/null locations and limits |
| Shared tool bootstrap safety | Existing starter/tool workflow; tests/bootstrap.py and tests/tool_bootstrap_wrappers.py | /docs/building/development; not a UI example or general watch/HMR |
| Source-input verification/publication | Boolean callback and refresh profiles; native/Wasm/browser or host checks | /docs/building/testing; selected v2 versus legacy/unlinked evidence explained |
| Multi-file Code tabs and preview retention | /examples/todo, actual project files and running app | /docs/building/testing |
| Private VSIX/grammar downloads | /downloads/vscode/manifest.json and allowlisted downloads | /docs/building/development; private extension and formatter/toolchain limits |

## Gaps corrected in this audit

The async concept page incorrectly included retry among unsupported features.
The callback reference still limited callbacks to integers, and the ownership
page described one component instead of multiple static instances sharing one
page owner. Those descriptions now match the implemented slices.

Added Learn/Reference sections for refresh, static async composition, stream
delay, cycle diagnostics, safe tool bootstraps, source-plan verification labels
and project filename tabs. Boolean callback code is displayed from its actual
source through docs/examples.json, not pasted into Markdown. The new cycle
explorer entry displays the actual CLI test, with its Python orchestration
context stated explicitly.

## Verification is not universal

Every listed source example has its applicable tests; this does not give every
explorer item a portable publication receipt. Boolean callbacks and refresh
have declared-source-input receipts. Starter/callback/keyed/store legacy
associations retain narrower coverage. Flush, checkbox, static composition and
streams remain without linked stronger receipts even though their capability
and browser suites have been run. Code-only CLI examples are labeled source-only.
B001 retains expanding and strengthening those associations.

Later review increments add independent static owners, conditional mounting and
the first nonnested Loading boundary; see independent-async-children.md,
conditional-children.md and loading-boundaries.md. General dynamic trees, nested
readiness, Errored/Reveal and compiled streaming SSR remain planned. Each new
increment carries its own real example and Learn/Reference coverage.


## Outstanding validation findings

The one-time preview activation latch fixes eager/lazy toggling and the native
server now ignores SIGPIPE, with a passing health-after-signal reactor check.
A remaining ToDo preview issue is recorded: after adding a task and switching
Code/Preview, the same iframe document and no extra navigation can be retained
while the row disappears. The last reproduction is
build/logs/doc-coverage-todo-retention.log. Do not claim the final broad website
run passed or that ToDo state retention is resolved. Investigate under existing
B113/B007 lifecycle work; B104 coverage work is the current user-selected task.
