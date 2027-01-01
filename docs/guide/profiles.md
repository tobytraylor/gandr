# Choose a compiler profile

Choose the smallest profile that expresses the feature you need. Start with
the default synchronous profile; add a profile only when its inputs and
bounds are satisfied. A profile is a contract, not a promise that a nearby
syntax will be lowered automatically.

| Need | Profile and inputs | Bounded first slice |
| --- | --- | --- |
| Signals, GSX, keyed synchronous rows | default; `src/App.gsx` or a `build.goose` override | Scalar signals, static readonly HTMLElement/list props and the documented keyed records. |
| Async scalar functions | `--async SOURCE.gsx --support CAPABILITIES.goose --out build/out` | Bounded scalar/text, nominal enum and admitted flat/nested record results, explicit `await`, finite control flow, cancellation, cooperative continuation, and integer local/record-leaf `+=`, `-=`, `*=`, `/=` and `%=` updates with checked division/modulo guards. The source itself contains the async functions. |
| Async signal binding | `--async-view SOURCE.gsx --functions FUNCTIONS.gsx --support CAPABILITIES.goose --out build/out` | A static component owner with retained refresh, completed-image resumption, bounded async signals, selected effects, and documented Loading/Errored/Reveal combinations; dynamic ownership remains out of scope. |
| Job-free conditional view (private) | `--async-view SOURCE.gsx --out build/out`; add `--support EFFECTS.goose --support-namespace NAME` for effect helpers | A scalar, unkeyed `Show` owner with staged writes, inline event flush, readonly scalar props/memos and static Children. Caller lexical bindings stay live; events retain the receiving child's generation. Selected effect helpers/scalar cleanup are client-only; cleanup precedes branch removal/reapply. Lifecycle hooks, refs, dynamic render factories, Loading/Errored/Reveal and keyed Show remain rejected. |
| Public server functions | add `--server-functions SERVER.gsx` | Strict bounded codecs and controlled RPC; no auth, rich errors, or collections. |
| Server actions | `--actions SOURCE.gsx --functions SHARED.gsx --server-functions SERVER.gsx --support BACKEND.goose --out build/out` | One final action call, committed argument capture, bounded scalar/text prefixes, and busy/token/cancellation authority. |
| Keyed rendering | default keyed syntax | Eight rows per flat list, or two-level nesting with two rows per participating list, within 63 stored fields. Named readonly list props retain source ownership; keyed ref slots and async nesting remain excluded. |
| Dynamic collections | opt in to the documented experimental collections profile | Preserve its cached-template, row-count, and resumption limits; it is not the default backend. |
| Async collection rows | `--collections SOURCE.gsx --functions FUNCTIONS.gsx --support CAPABILITIES.goose [--support-namespace NAME] --out build/out` | One i64 result per keyed row with one direct i64 member argument, at most 32 rows, coherent per-row replacement, Loading, refresh and one lexical Errored/retry boundary per row. Scalar locals/memos/effects/cleanup and named row event lifecycle compose with pending work. No shared mutation transactions or SSR. |

Do not combine profiles by guessing. Read the profile's design card and use
the exact inputs shown above. `gandr check` validates the current project, but
it is not a substitute for selecting a specialized `gsxc` profile and its
required files. Keep server/native capability files out of browser inputs.

The job-free conditional view is a private implementation slice behind the
existing `--async-view` flag, not the default project profile. It must contain
an unkeyed `Show` and must omit `--functions`. Omit `--support` for print-only
effects; provide the explicit support module for the bounded
synchronous effect/cleanup slice. Use the functions/support form whenever the
component actually reads an async function.

The job-free profile reports unsupported lifecycle hooks, keyed `Show`, and
`Loading`/`Errored`/`Reveal` at the authored hook, attribute, or tag. Keep
conditional views unkeyed in this profile. Use the applicable async profile
when you need a supported async boundary.

Private async-view entries can import project-local components with
`import .RouteA;`. The shared application-state example keeps root state while
`Show` remounts two child views; readonly props and typed callback props cross
that boundary. Its async form includes a real async signal; the private job-free
form uses the same ownership and callback rules without task frames. Neither
form provides URL/history routing. See
[the actual project](../../examples/async_app_state/README.md).

Private static async-view owners may use direct scalar `latest` previews in
supported input value/checked and control disabled bindings, including readonly
prop forwarding. This control publisher keeps ordinary content/effects coherent;
it excludes UI/keyed boundaries, refs, Children, server functions/actions and
streaming. See [latest](../reference/latest.md).

In that same private static shape, direct rendered `isPending(sourceOrMemo)`
can inspect unrevealed updates through readonly scalar props. Status publication
does not release held content/effects. First-load readiness, event queries,
dynamic/boundary status and generic error inspection are not supplied by it.

Server actions are a separate profile: do not combine them with `--async` or
`--async-view`. The current slice does not provide concurrent optimistic
transactions, automatic rollback/revalidation, or unrestricted action syntax.

For a derived value, the source-backed example is available through the
following directive:

<!-- example: doc-derived-example -->

See the [async compiler contract](../design/async-compiler.md),
[server-function contract](../design/server-functions.md),
[keyed rendering](../design/keyed-rendering.md), and
[collection profile](../design/client-collections.md) for current bounds.
