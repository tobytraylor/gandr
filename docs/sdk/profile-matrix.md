# Gandr 0.1 supported profile matrix

Select one row before authoring. The rows describe qualified bounded profiles
in the 0.1 candidate; they are not a feature-combination promise.

The shared limits most useful during authoring are 63 reactive state
fields/slots per generated page, 256 UTF-8 bytes for an owned value or string
literal (not the total static HTML/template budget), two record levels with at
most eight scalar leaves for admitted local async records, eight async signals
in an ordinary non-Reveal static owner, sixteen logical DOM refs, and four
action result targets. Reveal composition has a separate documented bound of
sixteen async signals and Loading boundaries. Server record codecs remain
flat-record profiles. These are compiler/runtime limits, not targets to fill.

| Profile | Select with | Use it for | Included boundary | Do not assume |
| --- | --- | --- | --- | --- |
| Default GSX | `gandr check/build` or `gsxc` without async flags | Synchronous components and native/browser apps | Signals, derived reads, effects, records, bounded lists, callbacks, Children/context, keyed synchronous rows and static refs | Dynamic ownership, general stores/graphs, async functions, server calls or arbitrary collection behavior |
| Standalone async | `bin/gsxc SOURCE --async --support CAPABILITIES.goose --out build/out` | A resumable function or task frame | Bounded scalar/text, nominal enum and admitted flat/nested record values; two record levels/eight scalar leaves; explicit `await`, finite conditionals and loops, cancellation and cooperative continuation | UI boundaries, general iterators, local typed recovery, fairness or dynamic ownership |
| Static async view | `bin/gsxc SOURCE --async-view --functions FUNCTIONS.gsx --support CAPABILITIES.goose --out build/out` | One static component owner with async signals | Retained refresh, completed-image resumption, up to eight browser-safe async signals, selected effects and documented Loading/Errored/Reveal combinations | Dynamic children, arbitrary nested ownership, every boundary/effect combination or streaming SSR |
| Server functions | Add `--server-functions SERVER.gsx` to the supported async-view command | Typed server reads and bounded RPC | Separate native/browser modules, strict scalar/text/flat-record codecs, controlled development transport and SSR in-process calls | Production HTTP, auth/context, rich errors, nested/collection codecs, streams or database readiness |
| Server actions | `bin/gsxc SOURCE --actions --functions FUNCTIONS.gsx --server-functions SERVER.gsx --support SUPPORT.goose --out build/out` | Explicit server writes | One final action call, up to four result targets, committed argument capture, bounded integer/bool/text preparation, busy/token/cancellation authority and retry behavior | Combining with `--async` or `--async-view`, concurrent optimistic transactions, automatic rollback/revalidation or unrestricted action syntax |
| Collections | `gsxc --collections --support HELPERS.goose` | Experimental runtime-sized client rows | Cached-template rows, compiler-controlled ordering/identity and bounded dynamic-value packets | Default-backend SSR/resumption, nested lists, row-local async state, general draft recovery or general field tracking |
| Stream output | Add `--stream-output` to the documented static async-view command | The bounded output/stream example | Up to 32 output regions including the root, literal text up to 128 bytes, i64/bool dynamic values and six intrinsic tags (`main`, `section`, `h1`, `p`, `footer`, `div`) | A standalone stream language, general `Stream<T>`, arbitrary attributes/tags, or automatic HTTP/GSX subscription wiring |

## Safe combinations

Use only combinations shown by a source-backed example. The most common valid
paths are:

- default GSX → `gandr build` / `gandr dev`;
- standalone async → native or Wasm task/frame execution;
- static async view → `--functions` and `--support`;
- static async view + server functions → add the explicit server input;
- server actions → use the separate `--actions` profile and its shared/server/backend inputs;
- static async view + stream output → add `--stream-output` to that command.

Collections use a separate compiler backend. Do not combine collections with
the default resumable async ownership claims. Server functions and actions have
separate generated code boundaries; do not import native capabilities into
shared/browser code.

## Fast profile checks

Before changing source, answer these questions:

1. Is the entry a component, a standalone async function, a server function or
   an action?
2. Which files provide functions, server declarations and support capabilities?
3. Does the example's Reference page show the exact command line?
4. Does the operation remain inside the row's value, field, owner and transport
   limits?

If any answer is unclear, run `gandr check .` and consult the profile-specific
Reference page before adding syntax. The compiler's diagnostic and its offline
guide are the authority when an example and a remembered API disagree.

The detailed contracts remain online repository documentation under
`docs/reference/`, `docs/learn/` and `docs/design/` (compiler, async, actions,
collections and stream runtime). This installed matrix deliberately keeps the
profile rules and exact command shapes in one small version-matched file.
