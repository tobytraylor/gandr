# Compiler-generated async functions

First B004 slice, December 9, 2026. The compiler and runtime are Goose. This is a separate, bounded **function-lowering profile**, with a separate [bounded async signal/component bridge](async-signals.md). This function profile alone is not full Solid 2 scheduling or typed local recovery.

Open `/examples/async-functions` for actual source and an executing native/Wasm browser demo. [Parallel.gsx](../../examples/async/Parallel.gsx) declares one external capability, a synchronous arithmetic helper and two ordinary async functions. The compiler generates their frames, readiness checks, calls, branch/statement continuations and task completion wiring. It recognizes function contracts rather than names such as `fetchNumber`.

```gsx
extern async fn fetchNumber(id: i64) -> i64;

async fn loadPair(id: i64) -> i64 {
    let first = fetchNumber(id);
    let second = fetchNumber(id + 1);
    return first + second;
}
```

The `async fn` / eventual `-> i64` model follows the agreed design. **`extern async fn` is a provisional first-profile capability binding**, not a settled general FFI or server-function API. [capabilities.goose](../../examples/async/capabilities.goose) is the separately supplied ordinary-Goose adapter: it maps a declared name and ready argument to a B003 request. The demo maps requests to HTTP endpoints that return integers. A real operation needs an appropriate adapter; the compiler does not turn arbitrary synchronous Goose I/O into nonblocking I/O.

## Build and tests

```bash
python3 scripts/build-reactor.py
npm test -- --async-only
npm test -- --site-only
make run
```

Direct compiler invocation from the project root:

```bash
scripts/gsxc examples/async/Parallel.gsx --async \
  --support examples/async/capabilities.goose \
  --namespace compiled_async --out build/compiled_async
```

`src/compiler/async.goose` reuses the shared lexer/expression AST and emits ordinary Goose model/client code. `src/runtime/tasks/async_frames.goose` supplies owned storage; [B003](task-api.md) supplies typed stores/tasks, generation-safe completion, deadlines and cancellation. Compiler-owned function results use B003 `deferred` tasks, which allocate a pending result without enqueuing a fictitious host operation. Expressions and continuations are generated code, rather than a handwritten application graph or a new bytecode interpreter.

The generated code references the canonical task package instead of copying its namespace/types into each program. The launcher records the local runtime package path in imports; generated source compilation currently requires that checkout. The compiled binary/Wasm does not need source files to execute. General relocatable distribution/versioning remains release work. A native root importing the generated model must satisfy its `async_tasks` package requirement; generated browser entry points declare it automatically. The native and browser host adapters are explicit and separate from application function lowering.

The focused suite is part of the normal test workflow. It runs the same assertion-bearing fixtures natively and in Wasm and compares complete output, tests compiler rejection/output preservation, bounded task exhaustion, superseded callbacks, warmed Wasm memory reuse, and real native/Wasm HTTP. The website suite reads the actual displayed file, executes the preview in Chromium/Firefox, checks success/failure/new invocation, and validates the explorer controls. Separate result reports preserve source hashes and scope; passing these checks does not validate all future async behavior.

## Implemented behavior

- Independent reached `let` initializers can begin while earlier values are unresolved. Consumers and synchronous arithmetic helpers wait for their required values. Function calls and live values are retained in owned generated frames, not references to a suspended C stack.
- A pending helper invocation does not prevent a later independent declaration from starting. In `let a = twice(fetchNumber(id)); let b = fetchNumber(id + 1);`, both requests start, then twice receives its resolved argument. A helper body does not start with an unresolved parameter or suspend at its first parameter read. Likewise, a dependent request starts as soon as its own inputs are ready without joining unrelated siblings first. [Six source-backed lessons](../../examples/async_dependencies/README.md) and `python3 tests/async_dependencies.py` exercise helper composition, dependency pipelines, argument joins, explicit await, selected branches and unused owned work on native/Wasm. The Learn guide is `/docs/concepts/async-dispatch`; source browsing is `/docs/examples/async-dependencies`.
- `let value = await operation(...)` and standalone `await expression;` are sequencing barriers. A standalone `print(scalarExpression)` waits and executes before progressing. Helpers in this first slice contain one pure scalar return expression, so they cannot hide side effects or async starts.
- Ordinary `if` waits for its condition before selecting a branch or reaching later statements. `&&`, `||` and conditional expressions evaluate only the needed operand/branch. Earlier independent work keeps progressing. Braced blocks supply lexical name scope; the runtime owner in this slice is the invocation, not a general new cancellation scope for each block. It does not settle richer block/return/resource contracts.
- Normal function completion waits for all reached initializers, including unused owned operations. A ready return does not hide an owned failure. Nested function results become ready only after their own work finishes. Completed call results are copied into frame slots and their task storage released.
- Root cancellation, supersession, deadline or observed failure stops the invocation and cancels exclusively owned pending work. Late/wrong-owner/wrong-generation callbacks cannot publish. Only B003's structured error envelope is supported; no local catch/recovery, rich typed error payloads, shared work, independently cancelled child scopes or concurrent-error selection contract is claimed.

## Current limits and next slice

Defined async functions take **zero to four i64/bool/bounded-string parameters and return an eventual i64/bool, bounded string or flat record**. Pure helpers retain scalar results. External capability adapters remain i64-to-i64, and the standalone `--async` browser entry retains one i64 parameter; use ordinary wrapper functions for composition. Intermediate booleans, comparisons, short-circuit operations and scalar arithmetic are supported. Synchronous helpers use the same parameter bound and a single return expression matching the declared scalar type. The December 10 [owned value extension](async-values.md) adds bounded string/flat-record results and intermediate values. String arguments are copied into the owned payload store before frame suspension and read back by the generated callee; see the source-backed [bounded string argument example](../../examples/async_string_args/Component.gsx). Arrays, closures, mutable locals, loops/iterators, imports in authored async input, effects, async signals and markup are not lowered by the standalone function profile. Division/remainder are rejected in this profile. Ordinary Goose runtime aborts and arithmetic/trap behavior are not converted to recoverable task failures.

There are at most 16 function definitions, 16 live function frames, 64 value slots and 64 control-flow instructions per function, and 32 B003 task nodes per invocation. Compile-time call cycles are rejected with a deterministic named path (for example, `recursive/cyclic ... cycle: first -> second -> first`) and the diagnostic points at the participating source input; a reused-helper diamond remains valid. Exceeding the bounded call-graph depth is reported separately as a compiler capacity/depth limit, not as recursion. This is still not general B051 runtime wait-graph or deadlock-freedom coverage. Capacity exhaustion fails the owned invocation rather than deadlocking it. Service has a bounded progress budget; these finite scalar programs do not establish preemption/fairness for arbitrary CPU loops. The browser diagnostic adapter accepts i32 control inputs; the generated model's continuation cells use i64, including program-local handles for owned payloads. The demo HTTP input range is deliberately restricted.

One root deadline uses monotonic time, with invalid initial clocks/deadlines rejected. The ordinary HTTP adapter supports the existing bounded test transport, not production TLS/DNS/database APIs. The browser/native HTTP harnesses and handwritten capability adapter remain infrastructure. The component output runtime, general reactive ownership, async view publication, automatic browser Promise bindings and recovery handlers still need integration.

This milestone validates the first compiled-async-pipeline checkpoint in [the Par review](par-adoption-review.md). The next bounded [async signal/component bridge](async-signals.md) now reuses this machinery for coherent refreshes and completed SSR/resumption. General output-handle lowering and B005/B007/B052 remain separate work.


## Multiple-parameter extension

[MultiArguments.gsx](../../examples/async/MultiArguments.gsx) exercises four-parameter async functions and pure helpers. Independent argument expressions are started before waiting for their combined readiness; a callee starts only once every argument is ready. Existing branch/short-circuit and explicit-await sequencing barriers still apply. Parameter values live in the owned frame across suspension, rather than borrowing caller temporaries. A failed argument cancels exclusively owned siblings and prevents the callee from running on incomplete data.

Generated models expose `begin_arguments(function, arguments, now, timeout_ms)` with signature-specific arity and bounded text-handle validation before dispatch. The older single-argument `begin_function`/`begin` entry remains available where its selected function has one parameter. These are generated host/runtime APIs, not additional authoring syntax. The four-value scalar/text parameter bound remains explicit. Bounded string/record results are now supported; rich parameters, default/optional parameters, variadics, nested/collection results and rich errors remain pending.

Async GSX calls track dependencies from every argument. Pure helpers can appear in arguments, memos, markup and effects, with target-specific aliases selecting the native or browser function module. The [server-function example](../../examples/server_functions/Component.gsx) exercises these paths with independent ID and multiplier signals. Its generated RPC codec preserves parameter positions and rejects arity/type/format errors before invocation.

The [multi-parameter regression summary](../../results/multi-arguments-regression.json) records the completed normal suite, shared native/Wasm and compiler checks, sanitizer evidence and current source hashes.


## Typed boolean extension, December 10

[Booleans.gsx](../../examples/async/Booleans.gsx) exercises mixed parameters, boolean async results, boolean pure helpers, logical/conditional expressions and typed printing. The type checker rejects integer/boolean substitutions and return mismatches. Generated entries validate boolean host cells as exactly 0 or 1 before admitting work. Owned frames reuse canonical scalar cells internally; no boxed value or JavaScript Promise implementation is added.

A successful false result is ready data, not a pending marker. RPC boolean results accept only `true`/`false`; malformed data becomes a structured decode failure and cannot publish. Generated wire completion now accepts only externally dispatched task tokens: a callback cannot resolve an internal deferred function result or a command that the host has not taken. Native runtime code continues to use the canonical B003 resolve/deferred APIs for internal computations.

The standalone browser diagnostic `total()` remains an i64 host export (boolean results are 0/1 internally); the generated JSON diagnostic renderer emits a typed boolean for a boolean root. Ordinary authoring sees the declared type, not these internal cells. External capability adapters still take and return i64; richer native capability signatures remain separate work.

The boolean extension passes the complete normal regression, 66 function runtime/parity/HTTP checks, 31 CLI checks and 41 combined native async ASan/UBSan cases. [Extension evidence](../../results/boolean-functions-regression.json); earlier milestone counts remain historical.

## Owned result extension, December 10

Defined async functions now also return bounded UTF-8 strings or shared flat records, with literals/member reads, forwarding through owned child frames, strict generated RPC codecs and typed JSON diagnostics. Zero-to-four scalar parameter and scalar synchronous helper limits remain. [Current ownership, bounds and evidence contract](async-values.md). Earlier integer/boolean milestone descriptions and counts are historical.

## Zero-argument functions, December 10

[ZeroArguments.gsx](../../examples/async/ZeroArguments.gsx), displayed at `/examples/zero-arguments`, uses `fetchDefaults()` and `defaultId()` without artificial inputs. Defined async functions and pure helpers accept empty parameter lists. Calls use the same owned frames, dependency waits, parallel starts, cancellation and deadlines as other signatures. Generated host entries use `begin_arguments(function, [])`; supplying an extra argument fails before dispatch. External adapters and the standalone diagnostic entry retain their explicit one-integer ABI.

The live [server-functions component](../../examples/server_functions/Component.gsx) additionally declares `signal application: string = loadApplicationName();`. Its source-less initializer runs once per owner and its completed value resumes without refetch or restart on unrelated source updates. This adds no refresh/retry syntax and no general async UI boundaries. See [signal semantics](async-signals.md) and [empty-body RPC contract](server-functions.md).

## Build-time task deadline

`gsxc --async-timeout-ms N` selects the generated root deadline in async/async-view
builds (1–60000 ms; default 1000). Explicit invocation timeouts still override
that default. A non-default async-view setting contributes to the resumption
schema so native and Wasm builds agree. The slower Reveal demonstration builds
select 15000 ms; this does not change ordinary builds or host HTTP defaults.

## Owned text parameters — December 13

B139 extends defined async functions and pure helpers to zero-to-four mixed
i64/bool/string parameters. Text is bounded to256 UTF-8 bytes and copied into
owned program payload storage before suspension. Generated begin_arguments
accepts an optional payload store and validates string handles before work.
Separate handles compare semantic bytes, not numeric identity. Pure helpers
still return scalars; external capability adapters remain one i64-to-i64.
Server profiles with public string parameters use checked v5 packets; see
[server functions](server-functions.md#owned-string-argument-extension--december-13)
and [text](text-values.md). Earlier scalar-only milestone limits are historical;
nested/collection parameter types and general strings remain unimplemented.

## Native capability result extension — December 14

B181 extends the provisional `extern async fn` adapter to return an existing
bounded UTF-8 string or flat record (and booleans), retaining one `i64` argument.
`--native-host` is a build option for the server-function async-view/action
profile, not another authoring syntax. Its Goose support module supplies
`start(id, tag, port, request)` and `cancel(id, tag)`; these submit or cancel
work without pumping the event loop. Native completion enters the reactor's
ordinary copied event queue before generated task decoding.

The compiler emits a native-only `${namespace}_native_values.goose` module with
schema-derived record fields and strict encoders. Adapters create a named record
and encode it into the existing GSX1 owned-result packet. Browser output excludes
this module, private capabilities and the native adapter. The existing result
bounds, cancellation/generation checks and coherent publication rules still apply.
This is not a general host plugin ABI, rich capability-parameter support or a
production database contract. See the actual `examples/database_reads` sources;
`tests/native_results.py` exercises owned decoding and late-result rejection.

## Synchronous owned-text helper results — December18

Defined synchronous helpers additionally return `string` through the existing
av::Text value, retaining one pure return expression. Literal, parameter,
conditional and nested helper results are supported. A generated async caller
copies the returned bytes into its program payload store before marking its
result slot ready. Components can use the same helper as a derived text signal.
No borrowed string survives suspension; the existing256-byte UTF-8 bound and
program payload capacity remain. Synchronous external capabilities remain
scalar and record-returning synchronous helpers are not added.

The `examples/async_helpers` example calls preserveName(fetchName(id)); fetchName
is async and the synchronous call waits for its argument. This does not implement
B261 parameter-read suspension or reordering inside a synchronous function.
Evidence: scripts/build-async-helpers.py, native/Wasm conformance, and
Chromium/Firefox tests/async_helpers_browser.mjs. The controlled teaching preview
uses a completed native snapshot at build time, not per-request async SSR.
Both Goose library directories were consulted; reuse Gandr's existing owned
text/frame implementation, with no new dependency or string-library migration.

### Ordered synchronous helper locals

Initial helper-local slice; statement branching is extended below.

Synchronous helpers now accept pure local `let` bindings before one final return.
Each initializer is emitted as a real native local exactly once in source order;
repeated reads refer to that value rather than expanding/repeating its initializer.
The existing expression checker validates scalar/text types and helper calls.
The current64-expression/local limit remains; duplicate bindings and await in a
synchronous body are diagnosed. Statement if/loops/print and mutation are not
added; conditional expressions remain available. The text helper example now
uses local fallback/selected values, with native/Wasm/browser conformance. A
separate native scalar-local probe and five rejection cases are in
tests/async_helpers_cli.py. These are synchronous locals, not held async frames
or B261 transparent async parameters.

### Synchronous helper branches

Pure helpers now support ordinary if/else statements, branch-local let bindings
and typed returns on every path, including an early-return branch followed by a
final return. Each branch receives its own lexical environment; branch-local
names cannot escape. Lowering retains a separate typed statement tree and emits
ordinary native Goose control flow, not another task coordinator. Calls still
wait for their arguments before entering the synchronous helper. Conditional
expressions remain supported where a value expression is required.

The existing expression/call graph checks and64-value/16-level bounds remain.
Missing returns, nonboolean conditions, branch-local name escapes, async calls
and await in a synchronous body are diagnosed. Loops, mutation, effects and
suspension inside synchronous helpers remain unsupported. The checked text-helper
example now uses if/else, with native/Wasm and both-browser execution; the scalar
probe covers an early return and a fallthrough return. Eight typing/scope/barrier
rejections and the six existing cycle/DAG checks pass.
