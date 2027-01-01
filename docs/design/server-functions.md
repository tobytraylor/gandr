# Typed server functions

December22 source correction: public server-function arguments/results reject
nested record shapes before emission. Use flat records at the RPC boundary;
private async helpers can still use supported nested records internally.
`tests/server_nested_signature_rejection.py` verifies diagnostics and preserved
last-valid output. The generated handler binds its compile-time-selected
decoder result directly, including signature-sized argument arrays, without a
second array copy. Flat-record and legacy enum native/Wasm checks qualify both
decoder paths. The wire protocol and body limits are unchanged.

Accepted direction, December 9, 2026; tracked by B016. Solid 2's [server-function guide](https://docs.solidjs.com/building-apps/server-functions/) and [runtime reference](https://docs.solidjs.com/reference/solid-web/server-functions/) guide this design. Server functions are part of current Solid 2's web/tooling stack; a router is optional.

A server-only function has one authored implementation. Native callers, including SSR, invoke it in process. Browser callers use a compiler-generated typed async reference that encodes arguments, invokes a generated backend endpoint and decodes the outcome. Database drivers, credentials and exclusively server-side helpers stay out of the browser build. The eventual result participates in ordinary async signals and dependency waiting; no resource/subscription/callback authoring layer is added.

Illustrative syntax, provisionally used for the first prototype:

```goose
server async fn getUser(id: i64) -> User {
    return db.findUser(id);
}

fn Profile() {
    signal userId = 17;
    signal user = getUser(userId);
    return (<h1>{user.name}</h1>);
}
```

`server` declares execution location. It does not supply authorization or make a mutation safe to rerun in a reactive computation. Reads and explicitly invoked mutations need separate execution/retry/revalidation contracts. Authentication, authorization and argument validation belong in the actual server invocation path, including native SSR; transport checks alone do not establish them. Arguments crossing the boundary are untrusted even when the client is typed. Ordinary captures cannot silently transport server resources; component values must be passed explicitly through supported codecs.

Keep server-only definitions/imports excluded from Wasm through src/compiler/build boundaries, with errors for illegal client references. Use stable function identities, versioned wire/schema agreement and an explicit route registry. Never expose arbitrary function names, SQL or an unrestricted invocation mechanism. Rich typed payload/result/error codecs must be generated from shared type information. Cancellation propagates through owned tasks where the transport/driver supports it; aborting a client request cannot promise rollback of a database write or interruption of arbitrary foreign code.

## First implementation slice

Connect the existing bounded scalar async GSX owner to generated server-function references and native dispatch. Start with a bounded signature-sized sequence of i64/bool arguments and an i64/bool result, explicit server source input, native direct calls, browser POST calls, bounded framing/validation and exclusive task cancellation. Preserve completed SSR/no-refetch resumption and coherent held refreshes. Publish a source-backed example and test native/browser behavior, malformed/unknown calls, server-only code exclusion and supersession/disposal. A controlled server-side async capability can validate this machinery before choosing a real database driver.

This does not authorize building a new ORM or authentication system. Database adapters (B025), richer values and error recovery (B009/B052), application security/auth integration (B083), mutations (B014), streaming returns/SSR (B020) and production HTTP (B023) remain separate work. The bounded scalar implementation below establishes only this first path. Final keyword spelling, general module/import integration and richer function types remain open.

## Implemented scalar profile

The first slice is implemented in the Goose compiler's [server-function emitter](../../packages/compiler/server_functions.goose) and existing async-function/owner emitters. [Server.gsx](../../examples/server_functions/Server.gsx) contains the server-only declarations and private helpers; [Functions.gsx](../../examples/server_functions/Functions.gsx) supplies shared async composition; [Component.gsx](../../examples/server_functions/Component.gsx) consumes both a direct server call and a shared wrapper through ordinary signals. `/examples/server-functions` displays the actual server source and embeds the executing `/server-functions` component.

```sh
scripts/gsxc examples/server_functions/Component.gsx --async-view \
  --functions examples/server_functions/Functions.gsx \
  --server-functions examples/server_functions/Server.gsx \
  --support examples/server_functions/capabilities.goose \
  --namespace server_function_model --out build/server_functions
python3 scripts/build-server-functions.py
npm test -- --server-functions-only
```

The additional `--server-functions` input currently accepts only the scalar async profile's function declarations. `server async fn` marks public endpoints; unmarked helpers and external capabilities in that input remain private. Shared functions and component expressions cannot reference private helpers/capabilities. Server declarations in shared input are rejected. External capabilities must be in the server-only input for this profile, so the ordinary Goose support adapter never becomes a browser dependency. Imports, constants and real driver code can live in that native adapter. The server function input supports ordinary Goose imports.

The view can import project-local GSX components with dotted paths. Their
source hashes participate in the shared native/browser schema. Imported view
components use the types and helpers already visible to the entry view. Declare
ordinary Goose helper imports in the shared or server function input. The
Dashboard's `Charts.gsx` is a working example of this boundary.

The compiler emits distinct native and browser state/function/owner modules. The native modules retain real function bodies and invoke server functions through owned in-process continuations. Browser modules contain generated RPC steps and exclude private server bodies/helpers and the capability adapter. Both use the same completed state schema, allowing initial SSR to resume without refetching or DOM rewriting. This example's completed image is now 104 bytes, including the integer and boolean sources and derived values. Coherent refreshes, supersession and disposal reuse the existing async owner and canonical B003 tasks.

### Identity, codec and dispatch

The generated `server-functions.json` lists an explicit public registry. Function identity hashes the generated module namespace, public name and ordered parameter/result signature, such as `(i64,i64)->i64`; declaration reordering preserves the identity. Each endpoint is `/_gsx/rpc/STATE_SCHEMA/FUNCTION_ID`. Server source changes version the state/endpoint schema, and unknown functions/build schemas return 404. Function IDs are routing identities, not credentials.

Typed arguments are encoded in a bounded POST body whose accepted shape is derived from the declared signature. Zero-argument functions require an exactly empty body; whitespace, a newline or a dummy value rejects. Nonempty argument lists use canonical ASCII scalar lines with no trailing newline: i64 uses decimal, bool uses exact `true` or `false`. Manifest format 4 identifies `typed-server-functions-v4`; the state/endpoint schema marker was bumped so old wire builds cannot silently mix with this profile. The generated native dispatcher rejects wrong argument counts, empty positions, noncanonical and out-of-range values before invocation; successful results use the declared scalar representation, including the full signed integer range and exact boolean tokens. The browser decodes the response according to the declared types. Integer and boolean tokens are not interchangeable. This avoids introducing a JSON runtime for scalar values. Bounded flat record/string results are now supported by the [owned value extension](async-values.md); collections, rich parameters and generated typed error payloads are still pending; failures currently use existing B003 structured task status/error categories plus coarse HTTP status. Server failure bodies contain a generic message rather than internal backend details.

The generic browser capability host handles a new task operation for a same-origin POST packet. Application functions, IDs, codecs and reactive publication remain generated Goose. Requests carry `Content-Type: application/octet-stream` and `X-GSX-RPC: 1`, use same-origin credentials and reject redirects. Native SSR goes directly to the implementation rather than calling its HTTP endpoint.

### Bounded HTTP and ownership

The prototype transport now accepts POST **only** under the reserved RPC prefix. It requires Content-Length, caps the RPC body at 256 bytes, waits for fragmented bodies, rejects transfer encoding/duplicate lengths/extra buffered bytes, and preserves the absolute request deadline. Other application paths retain their restricted GET contract. Connections close after one response; keep-alive, chunking, general POST/forms/uploads and production HTTP remain B023.

The loopback-only RPC policy requires a local Host, the custom RPC header and the exact content type. If present, Origin must match the request's loopback origin and Sec-Fetch-Site must be same-origin; malformed/duplicate origin fields reject. Clients without browser origin metadata may call the public endpoint with the required headers. Responses use `Cache-Control: no-store`. This is neither an authentication system nor a deployable proxy/origin policy; the current demo is intentionally public. Protected data must wait for actual auth/authorization integration applying to both native and remote invocation paths.

The generated dispatcher has 16 request frames with bounded task/I/O bookkeeping. Browser abort/disposal closes the RPC request; native disconnect handling disposes its task scope and cancels owned HTTP backend work. Late callbacks remain generation-checked. This demonstrates cancellation for the supported HTTP adapter; it does not promise database rollback, preemption or cancellation of every future driver.

### Verification and remaining work

[Native/build/HTTP/Chromium/Firefox evidence](../../results/server-functions-checks.json) covers direct SSR dispatch, matching native/browser values, no initial refetch, independent RPC overlap, coherent publication, failure/recovery, supersession/disposal and native cancellation draining. [Compiler checks](../../results/server-functions-cli-checks.json) cover private-code exclusion, illegal client references, stable IDs, schema versioning, unsupported declarations and preserved prior outputs after rejection. Signed i64 boundaries, malformed packets, unknown/private identities, cross-origin headers and fragmented/framing failures are exercised over real HTTP. Browser source dependency checks establish exclusion of private server modules; searching a Wasm artifact for one marker alone would not establish general confidentiality.

The backend lookup is an explicitly controlled HTTP capability, not a database integration. No ORM/database driver, authentication provider, mutation/retry API, closure capture, rich codec, streaming return or general source-module contract is selected by this prototype. Native request/auth context, deployment version negotiation, richer types/errors and generic transport adapters remain necessary before B016 or release gate R05 can close. B025/B083/B014/B023 remain separate backlog work.

The full normal regression suite passes, including 48 site checks and all eleven previews. This slice has 38 native/build/HTTP/browser checks and 12 compiler checks. The same harness also passes with an ASan/UBSan-instrumented reactor ([evidence](../../results/server-functions-sanitizer-checks.json)); its four standalone native fixture checks remain an ordinary build. LeakSanitizer is disabled in this environment, so no leak-free claim is made. Reproduce the instrumented server with `python3 scripts/build-reactor.py --sanitize`, then `npm test -- --server-functions-sanitize`. The 13 real TextMate/Oniguruma checks cover the added `server` modifier, and the packaged VSIX is rebuilt. [Initial one-argument regression summary](../../results/server-functions-regression.json).


### Multiple-parameter extension

The shared compiler supports a bounded signature-sized sequence of positional parameters in defined async functions, pure helpers and server functions. The public example calls `getScore(input, multiplier)` through a helper argument expression and a shared async wrapper, and also evaluates a two-parameter pure helper in a memo and inline markup. Updating either source invalidates its calls; the old coherent view remains visible until the new results and local derivations publish together. A public multi-parameter sum provides wire-position and signed-boundary conformance coverage.

The v2 wire body is `argument0\nargument1` (actual newline bytes), generalized to the declared arity. There is no trailing delimiter. Endpoint identities include the complete ordered signature; adding a parameter changes the identity, while reordering declarations preserves it. The existing body bound remains an explicit transport capacity rather than an authoring arity rule. No new JavaScript application logic or parameter packing is authored by the user; generated Goose performs it and the host forwards the POST bytes.

Current extension evidence: 42 server-function checks, 13 compiler checks, 55 shared async runtime/parity checks, 26 shared async compiler checks and 36 combined native async sanitizer cases pass, together with the complete normal regression suite. The server-function HTTP/browser harness also passes against the rebuilt ASan/UBSan reactor; standalone fixture/build checks in that harness remain uninstrumented. The first one-argument milestone counts above are historical. [Current multi-parameter regression summary](../../results/multi-arguments-regression.json).


### Typed boolean extension, December 10

Server functions, shared async functions and pure helpers accept a bounded signature-sized sequence of mixed i64/bool parameters and return i64 or bool. The example's public `matches(id, expected, includeAll)` predicate returns a boolean consumed directly by `signal matched: bool = matches(input, 17, includeAll)`. A boolean source toggles the predicate, and a shared `both(bool, bool)` helper derives another boolean. This matching demo supplies no authorization policy.

The v3 manifest includes every argument and result type in the signature identity. Stored boolean cells are checked as 0/1 at generated entries and during completed-state validation; wire values are the exact words `true` and `false`. Numeric `0`/`1`, alternate casing, empty values, wrong positions and trailing whitespace/delimiters reject. The decoder identifies the result type from the owned dispatched RPC task, rather than guessing from the response body. Both integer-to-boolean and boolean-to-integer coercions are compile errors.

Native SSR runs the predicates in process. Browser activation reuses the completed 104-byte state without refetching. Updates hold integer and boolean results until coherent publication; false settles normally. Invalid response tokens fail decoding while retaining the prior ready view, and a new input can recover. Toggling only the boolean source does not refetch integer calls whose arguments remain unchanged. General dynamic dependency tracking, rich payloads, database adapters, auth and mutations are still separate work.

Verification for this extension: 66 shared async runtime/parity/HTTP checks, 31 async compiler checks, 50 server-function native/build/HTTP/browser checks, 16 server-function compiler checks and 41 combined native async ASan/UBSan cases pass. The complete normal regression and the same 50-record server-function harness against the ASan/UBSan reactor pass. The five standalone native fixture checks and source/build checks in that harness are uninstrumented; LeakSanitizer is disabled. All 48 site checks include the updated source and executing boolean toggle. [Boolean extension regression summary](../../results/boolean-functions-regression.json). Earlier counts above describe prior milestones.

## Owned string/record result extension, December 10

The [new source-backed example](../../website/routes/docs/examples/async-records.gsx) uses the same generated native/browser path for shared flat User records and bounded UTF-8 strings. Manifest v4 includes record fields and full-shape function identities; generated schema-ordered result framing validates UTF-8, lengths, canonical tokens and exact payload shape before allocation/publication. Arguments remain scalar and request framing limits are unchanged. See [the complete value contract](async-values.md) for supported types, ownership, image layout, verification and remaining gaps. The scalar example above remains valid; its earlier v1/v2/v3 milestone evidence is retained as history.

## Zero-argument extension, December 10

Defined server functions now accept empty parameter lists. `defaultNumber()` reaches a real native capability through `defaultLookupId()`, and `applicationName()` returns owned text through the same typed dispatcher. The component declares `signal application: string = loadApplicationName();`; it runs once per owner, participates in completed SSR and resumes without a browser call. Ready zero-dependency results survive unrelated source updates. There is no new same-input refresh/retry API.

A zero-argument browser stub sends the existing internal URL/body separator followed by zero body bytes. HTTP Content-Length framing and origin/header checks remain unchanged. The native decoder accepts only an exactly empty body for that signature. Existing v4 nonempty encodings and result framing are unchanged, so the wire version remains v4; the full signature identity distinguishes zero-argument endpoints and source-derived schemas reject mismatched builds. Extra authoring/host arguments fail before dispatch.

The source-less native-owner case also waits for actual controlled I/O, publishes a valid completed image, restores without new work and rejects late completion after disposal. The native/Wasm function fixture covers empty signatures, independent fan-out, false/text results, extra-argument rejection, failure, deadline and cancellation. [Current extension evidence](../../results/zero-arguments-regression.json).


## B133–B136 boundary and complete-app integration — December 13

Loading, static Errored scopes and Reveal now use these same generated
native/browser functions and v4 RPC registry/codecs. Native SSR calls in process;
browser updates dispatch independent RPCs eagerly. December24 two-panel evidence
also verifies one failure/recovery does not replace the sibling's completed
result. Coarse transport/backend
failure projects safe fallback output; generation-checked retry retains it and
browser abort cancels real native HTTP work. Completed safe-error and success
images resume without refetch. See [the bounded contract](server-boundaries.md),
[complete dashboard](../../examples/apps/dashboard/README.md), Learn
/docs/building/full-stack-boundaries and Reference /docs/reference/server-boundaries.
Prior statements excluding this composition describe older slices. Rich/domain
errors, auth/context, database, mutations, production transport and streaming
remain pending; no wire-format expansion or new resource API is introduced.

## Owned string argument extension — December 13

B139 adds zero to four mixed i64/bool/string parameters to defined async
functions and pure helpers. Arguments use the canonical owned UTF-8 Text
representation (256 bytes); begin_arguments captures its payload store and
validates handles before work starts. Caller storage cannot become a suspended
borrow. Pure helpers retain scalar results; extern adapters remain i64-to-i64.

Only profiles with public string parameters select registry format5 /
typed-server-functions-v5 and /_gsx/rpc/v5/SCHEMA/FUNCTION. Every request in such
a profile has GSXA1\n followed by ordered scalar lines or length:bytes\n text
fields. Strict canonical tokens, UTF-8, bounds, exact arity and EOF validation
precede invocation. Total HTTP body is384 bytes; excess aggregate fails before
dispatch. Scalar-only v4 profiles and result codecs retain their prior framing.
The internal task Request buffer is512 bytes; that is not the transport limit.
The native dispatcher uses owned request-local stores. Four maximum-sized text
arguments may run in process while exceeding the browser packet limit.

The dashboard's actual MetricLookup component, shared loadMetric and server
metricByName exercise edits, empty/Unicode input, supersession, no-refetch
resumption and private-code separation. It uses deterministic HTTP data, not a
search database. General strings/record parameters, auth, mutations and streams
remain pending. See [text contract](text-values.md) and the public Text reference.

## Explicit writes: first server-action profile

B157–B159 add a separate `--actions` slice: `server action fn` is callable from
an explicit event assignment to a scalar result signal. `isPending(result)` is
compiler-owned reactive pending state. Rendering, input edits and restoration
never dispatch the action. Native execution uses the real Goose body; browser
execution posts through the existing strict generated registry and codecs.

The actual preferences example stores validated values in native process memory.
It is not database persistence or a general auth/optimistic/revalidation API.
Its static owner is separate from `--async-view`; the two profiles cannot yet be
combined in one component. [Action contract and evidence](server-actions.md).

## Flat-record request parameters

Server functions may accept a declared flat record. The generated browser
request uses the owned `async_values` payload store: a record marker is followed
by fields in declaration order, with bounded UTF-8 fields length-checked and
validated before the server task starts. The native dispatcher rebuilds the
request-owned record handle, so the function sees the same typed value as a
local async call. The source-backed example is
[`RecordParameters.gsx`](../../examples/server_functions/RecordParameters.gsx).

This extends the bounded codec; it is not JSON, a general object serializer,
nested records, collections, or arbitrary user-defined types. The record schema
is included in the generated manifest and endpoint identity, so field order or
type changes produce a new schema. Parameters remain limited to the supported
flat record field types and current request/record capacity.

Focused execution coverage in `tests/server_record_parameters.py` uses the
canonical `RecordParameters.gsx` / `RecordParametersServer.gsx` sources to
generate the browser request, split and decode its endpoint/body, dispatch the
native function, encode its result, complete the browser task, and compare the
native and Wasm outcomes. It also rejects malformed boolean and UTF-8 payloads.
This is generated codec/dispatch evidence, not a claim of a production HTTP
server or general nested-record support.


## Trusted native read context (B178)

Server async functions may declare a first RequestContext parameter; all call
sites omit it. Public arity and codecs contain only the other parameters. Native
programs and SSR owners retain a request-local handle; nested/shared wrappers
inherit it. Context-dependent transitive RPC callers require the host admission
hook as well. The /auth-reads example validates cookie-backed SSR, no-store,
completed resumption and browser refresh. It uses the existing local auth host;
this does not supply general middleware, permissions or production auth policy.


## Imported fieldless enum codecs (B305)

The bounded async/server profile accepts imported Goose fieldless enum arguments
and results. Ordered member names and numeric values contribute to the endpoint
identity. Generated legacy/framed request decoders and GSX1 result codecs reject
unknown values. Integer/boolean and existing record profiles retain their wire
format; enum membership extends signature identity rather than changing their
framing.

`tests/server_enums.py` executes the checked-in `examples/server_enums` fixture:
generated browser work packets decode through the native RPC decoder, native
results encode as GSX1, browser tasks complete with the declared enum value,
and Wasm accepts valid result decoding and rejects unknown admission. Changing
enum membership changes the endpoint. This is a focused codec proof, not a
live HTTP transport demonstration or general nested/collection codec support.

## Flat-record request and result together

The [record round-trip example](../../examples/server_records/RoundTrip.gsx)
uses the existing v5 request codec and typed record result codec in one public
endpoint. Its [shared declaration](../../examples/server_records/Functions.gsx)
constructs an owned record, and its
[server body](../../examples/server_records/Server.gsx) returns that same type.
The focused proof covers request/result payload coexistence, malformed response
rollback and actual optimized client retry/disposal. See the
[qualification scope and unit-probe limit](server-record-round-trip.md).
This is additional evidence for the existing flat-record contract.
