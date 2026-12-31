# Compiler-generated async functions

December26 optional-local-typing increment: `let name: Type = initializer` and
`var name: Type = initializer` check the existing resolved type before binding
the local; synchronous helpers reuse the check for their pure let bindings.
Annotations use the existing function type resolver and nominal names. They
neither insert awaits nor change mutable/pending-call policy. The actual
[TypedLocals source](../../examples/async_records/TypedLocals.gsx) generates
byte-identical model code with or without valid annotations; native/O2 behavior
and scalar/text/enum/record mismatches are checked by
`tests/async_typed_locals.py`. Awesome Goose and Goose Index were consulted;
reuse the current type table and lowerer, with no library/runtime replacement.

First B004 slice, December 9, 2026. The compiler and runtime are Goose. This is a separate, bounded **function-lowering profile**, with a separate [bounded async signal/component bridge](async-signals.md). This function profile alone is not full Solid 2 scheduling or typed local recovery.

December26 adds ordinary `else if` chains for async functions and their pure
synchronous helpers. Parsing represents each continuation as an existing
branch in the prior branch's else arm; lowering, tasks and frame layout are
unchanged. The depth-16 block limit applies to chains as to explicit nesting.
The [ElseIf source](../../examples/async/ElseIf.gsx) and
`tests/async_else_if.py` exercise selected awaits, retained mutable results,
failure, cancellation and native/O2 execution parity. The ecosystem review
reuses this compiler's existing shared AST/branch emitter; Awesome Goose and
Goose Index did not identify a library that supplies Gandr frame lowering.

Open `/examples/async-functions` for actual source and an executing native/Wasm browser demo. [Parallel.gsx](../../examples/async/Parallel.gsx) declares one external capability, a synchronous arithmetic helper and two ordinary async functions. The compiler generates their frames, readiness checks, calls, branch/statement continuations and task completion wiring. It recognizes function contracts rather than names such as `fetchNumber`.

[`SavedLoop.gsx`](../../examples/async/SavedLoop.gsx) adds the first bounded
saved-loop slice. `for i in count { ... }` and the canonical half-open
`for i in start..end { ... }` evaluate their integer bounds once, store the
loop index in the generated async frame, and await each iteration's
work, and reuses bounded expression/task slots only after that iteration has
settled. The initial slice permits `let`, bounded `var` i64 accumulators,
`await`, `print` and nested expressions in the body; bounded `break`,
`continue`, and `return` target that loop's continuation or the function's
owned result. A return waits for the returned expression and any already-started
owned iteration work before resolving the function, then prevents later loop
iterations from starting. Arbitrary iterators remain rejected. Bounded loops may nest; each loop owns its index,
continuation and break/continue target, and the outer loop does not advance
until all inner iteration work has drained. Loop names are local to the loop
body. [`SavedLoop.js`](../../examples/async/SavedLoop.js) is a small JavaScript
comparison using deferred Promises; it shows the same bounded sequencing but
does not claim that JavaScript or Solid serializes unrelated work.

### Compound integer record fields — December24

Standalone async functions also accept `person.visits += next`,
`person.visits -= next` and `person.child.count -= await fetchNumber(id)` for integer leaves of mutable
record locals. The right-hand side becomes ready before the current leaf is
read and updated. The existing copy-on-write path rebuilds the affected
record chain before replacing the mutable root; immutable record and text
snapshots retain their previous values. Allocation failure preserves the old
root and payload accounting. Async field right-hand sides require an explicit
`await`, matching field `=` updates; the older scalar accumulator sequencing
rule below remains unchanged.

Boolean, string and record-valued compound leaves reject, along with immutable
roots and dynamic paths. The payload store retains its existing finite bounds
and ordinary Goose arithmetic behavior; this adds no overflow guarantee,
collection mutation, generic recovery, owner API or serialized format.
Source: `examples/async_records/CompoundRecord.gsx`; focused native/executed-Wasm
proof: `tests/async_record_compound.py`. Its existing `+=` native/executed-Wasm
and ASan/UBSan validation passes. The `-=` extension and awaited boolean/text
replacement have a separate focused proof in `tests/async_mutable_updates.py`;
native, executed O2 Wasm and ASan/UBSan qualification pass. Exact negative
diagnostics preserve prior outputs, including CRLF/non-BMP source. The
[source-backed viewer](/learn/examples/async-mutable-updates) is code-only.

### Bounded async loop accumulators

An ordinary `var total = 0` may be updated with `total += value` or
`total -= value` while a saved
loop is running. The accumulator is an i64 frame cell, so it survives an
`await` and is updated only after the RHS has become ready. It is not reset when
the loop rotates its iteration-local expression and task slots. The
source-backed `accumulate` function in `SavedLoop.gsx` sums three deferred
`fetchNumber` results; `tests/async_saved_loop.py` executes the same generated
program natively and in Wasm.

This is deliberately narrow: `+=` and `-=` remain limited to i64 accumulators, while
ordinary `=` replacement additionally supports i64, bool and bounded string
`var` locals. String values are handles into the append-only program-owned
payload store: assigning a new string changes the cell without releasing the
old handle, so immutable `let` snapshots remain valid across later awaits.
The store is bounded to 64 objects, an 8 KiB UTF-8 arena and 256 bytes per
string; exhaustion is reported as structured `CAPACITY` failure. Frame reuse,
cancellation and disposal do not reclaim payload objects; each invocation has
the same bounded store policy and callers copy successful results through the
existing async-values store. The
RHS must have the same type as the target. An async RHS of `=` requires an
explicit `await`; an unawaited async assignment is rejected rather than
silently choosing a later frame value. Mutable string assignment remains
bounded to this append-only policy; mutable captures escaping
the function, arbitrary iterators and general mutable state remain outside the
profile. Cancellation still drains and retires owned work before the frame is
discarded. The existing `+=` form intentionally retains its sequencing
consumer behavior: it waits for the RHS when that RHS is an async expression,
including a direct independent async call, and then accumulates the ready i64.
The conservative explicit-`await` gate applies to `=` replacement. Scalar `-=`
uses the same readiness and mutable-read safety rules as `+=`; record-field
compound updates require an explicit `await` for an async RHS. This does not
introduce string/boolean compound operations or new overflow behavior.

The December24 ecosystem review checked Awesome Goose and Goose Index before
extending this lowering. Their listed `goose-task` candidate concerns
caller-driven dependency scheduling; its source was unavailable in this pass,
so compiler/license compatibility was not reverified and no dependency is
selected. Reuse Gandr's existing compiler instructions, canonical B003 frames
and `async_values::replace_member` rather than introducing another executor.

### Nominal fieldless enum local replacement

Standalone async functions may replace a mutable local whose declared type is a
nominal fieldless enum with another member of that same enum. The value remains
an ordinal cell internally, but assignment checks exact nominal identity and
validity before suspension or publication. Enum compound updates (`+=`) remain
integer-only, and immutable locals, mismatched scalar/enum types and invalid
ordinals retain their existing diagnostics. The focused proof is
`tests/async_mutable_enum.py` with `examples/async_records/MutableEnum.gsx`;
enum records, RPC/action codecs, collections and dynamic ownership remain
outside this bounded increment.

The source-backed `MutableAssignment.gsx` example replaces an i64 value across
two awaits and updates a bool guard. Its JavaScript counterpart uses deferred
Promises for the same teaching comparison; it is not a consumer runtime
dependency.

An explicit awaited expression can initialize an integer `var`. Its ready value
is copied into the mutable frame cell before later statements run; an immutable
alias keeps its own snapshot across a subsequent wait and mutation. Unawaited
async mutable initializers still reject. `tests/async_var_initializer.py` uses a
separate small native/Wasm fixture to qualify this path without exhausting the
large loop harness's activation stack.

An unawaited async-dependent expression must not also read a mutable `var` cell:
the expression may resume after a later mutation, making its snapshot ambiguous.
The compiler rejects that combination. Copy the current value into an immutable
`let` first, or use an explicit `await` before reading or updating the accumulator.
This is a bounded safety rule, not general mutable-local dataflow support.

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

`packages/compiler/async.goose` reuses the shared lexer/expression AST and emits ordinary Goose model/client code. `packages/runtime/tasks/async_frames.goose` supplies owned storage; [B003](task-api.md) supplies typed stores/tasks, generation-safe completion, deadlines and cancellation. Compiler-owned function results use B003 `deferred` tasks, which allocate a pending result without enqueuing a fictitious host operation. Expressions and continuations are generated code, rather than a handwritten application graph or a new bytecode interpreter.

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

Defined async functions take a **bounded signature-sized sequence of i64/bool/bounded-string or supported flat-record parameters and return an eventual i64/bool, bounded string or flat record**. The compiler derives frame argument storage from each admitted program's maximum signature; it does not impose a four-argument authoring rule. Pure helpers retain scalar results. External capability adapters remain i64-to-i64, and the standalone `--async` browser entry retains one i64 parameter; use ordinary wrapper functions for composition. Intermediate booleans, comparisons, short-circuit operations and scalar arithmetic are supported. Synchronous helpers use the same signature-derived storage, ordered local bindings and typed conditional returns. The December 10 [owned value extension](async-values.md) adds bounded string/flat-record results and intermediate values. String arguments are copied into the owned payload store before frame suspension and read back by the generated callee; see the source-backed [bounded string argument example](../../examples/async_string_args/Component.gsx). Arrays, closures, general mutation, arbitrary iterators, effects, async signals and markup are not lowered by the standalone function profile; bounded integer-count and half-open-range saved loops, including bounded nesting, are the exception described above. Portable ordinary Goose calls inside async functions use the [bounded imported-helper contract](async-module-imports.md). Defined async functions also support checked i64 division and modulo as described below. Pure synchronous helpers still reject those operators. Other ordinary Goose runtime aborts and arithmetic/trap behavior are not converted to recoverable task failures.

There are at most 16 function definitions, 16 live function frames, 64 value slots and 64 control-flow instructions per function, and 32 B003 task nodes per invocation. Compile-time call cycles are rejected with a deterministic named path (for example, `recursive/cyclic ... cycle: first -> second -> first`) and the diagnostic points at the participating source input; a reused-helper diamond remains valid. Exceeding the bounded call-graph depth is reported separately as a compiler capacity/depth limit, not as recursion. This is still not general B051 runtime wait-graph or deadlock-freedom coverage. Capacity exhaustion fails the owned invocation rather than deadlocking it. Service retains a bounded 64-pass work budget per scheduler turn. In standalone `--async` and matched async-view owners, exhausting that budget enqueues one deduplicated `CONTINUE`; matched browser clients and native adapters resume on later timer turns. Action/server owner adapters consume the same protocol with owner-specific continuation handling; focused native/Wasm, cancellation, deadline, stale-wake and sanitizer proofs pass. While yielded, `service`, `advance`, and completion delivery may settle task outcomes and clocks but cannot execute another CPU step; only a live owner's drained `CONTINUE` clears the yielded guard. Counted loops use this same cooperative policy. This is not arbitrary synchronous-call preemption or a general fairness guarantee. The browser diagnostic adapter accepts i32 control inputs; the generated model's continuation cells use i64, including program-local handles for owned payloads. The demo HTTP input range is deliberately restricted. The [action/server continuation source group](../../website/routes/learn/examples/server-continuations.gsx) covers the owner-specific adapters; no new wire or serialized-state format is introduced.

`python3 tests/async_yield_guard.py` runs the same direct probe natively and in
Wasm. It checks paused CPU values across repeated service/clock calls and a
valid external completion, then drains continuations to finish the concurrent
work. Existing `tests/async_while.py` retains the real later-turn host,
cancellation and continuation-capacity checks.

One root deadline uses monotonic time, with invalid initial clocks/deadlines rejected. The ordinary HTTP adapter supports the existing bounded test transport, not production TLS/DNS/database APIs. The browser/native HTTP harnesses and handwritten capability adapter remain infrastructure. The component output runtime, general reactive ownership, async view publication, automatic browser Promise bindings and recovery handlers still need integration.

This milestone validates the first compiled-async-pipeline checkpoint in [the Par review](par-adoption-review.md). The next bounded [async signal/component bridge](async-signals.md) now reuses this machinery for coherent refreshes and completed SSR/resumption. General output-handle lowering and B005/B007/B052 remain separate work.


## Multiple-parameter extension

[MultiArguments.gsx](../../examples/async/MultiArguments.gsx) exercises multi-parameter async functions and pure helpers. Independent argument expressions are started before waiting for their combined readiness; a callee starts only once every argument is ready. Existing branch/short-circuit and explicit-await sequencing barriers still apply. Parameter values live in the owned frame across suspension, rather than borrowing caller temporaries. A failed argument cancels exclusively owned siblings and prevents the callee from running on incomplete data.

Generated models expose `begin_arguments(function, arguments, now, timeout_ms)` with signature-specific arity and bounded text-handle validation before dispatch. The older single-argument `begin_function`/`begin` entry remains available where its selected function has one parameter. These are generated host/runtime APIs, not additional authoring syntax. Argument storage is derived from each admitted signature; bounded payload, frame, text and request-body capacities remain explicit independent limits. Bounded string/record results are now supported; rich parameters, default/optional parameters, variadics, nested/collection results and rich errors remain pending.

Async GSX calls track dependencies from every argument. Pure helpers can appear in arguments, memos, markup and effects, with target-specific aliases selecting the native or browser function module. The [server-function example](../../examples/server_functions/Component.gsx) exercises these paths with independent ID and multiplier signals. Its generated RPC codec preserves parameter positions and rejects arity/type/format errors before invocation.

The [multi-parameter regression summary](../../results/multi-arguments-regression.json) records the completed normal suite, shared native/Wasm and compiler checks, sanitizer evidence and current source hashes.


## Typed boolean extension, December 10

[Booleans.gsx](../../examples/async/Booleans.gsx) exercises mixed parameters, boolean async results, boolean pure helpers, logical/conditional expressions and typed printing. The type checker rejects integer/boolean substitutions and return mismatches. Generated entries validate boolean host cells as exactly 0 or 1 before admitting work. Owned frames reuse canonical scalar cells internally; no boxed value or JavaScript Promise implementation is added.

A successful false result is ready data, not a pending marker. RPC boolean results accept only `true`/`false`; malformed data becomes a structured decode failure and cannot publish. Generated wire completion now accepts only externally dispatched task tokens: a callback cannot resolve an internal deferred function result or a command that the host has not taken. Native runtime code continues to use the canonical B003 resolve/deferred APIs for internal computations.

The standalone browser diagnostic `total()` remains an i64 host export (boolean results are 0/1 internally); the generated JSON diagnostic renderer emits a typed boolean for a boolean root. Ordinary authoring sees the declared type, not these internal cells. External capability adapters still take and return i64; richer native capability signatures remain separate work.

The boolean extension passes the complete normal regression, 66 function runtime/parity/HTTP checks, 31 CLI checks and 41 combined native async ASan/UBSan cases. [Extension evidence](../../results/boolean-functions-regression.json); earlier milestone counts remain historical.

## Owned result extension, December 10

Defined async functions now also return bounded UTF-8 strings or shared flat records, with literals/member reads, forwarding through owned child frames, strict generated RPC codecs and typed JSON diagnostics. Signature-derived scalar parameter storage applies to both async functions and synchronous helpers; the remaining limits are the documented payload/frame/value and transport capacities, not a four-parameter authoring cap. [Current ownership, bounds and evidence contract](async-values.md). Earlier integer/boolean milestone descriptions and counts are historical.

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

## Imported helper calls and nested record results — December22

The ordinary imported-helper bridge now recursively materializes already
declared nested nominal record results into owned payload handles. Child text
values are bounded and copied before their parent record is allocated; boolean
fields are normalized to the internal `0`/`1` representation, and any failed
child or parent allocation restores the payload count and byte usage. This is
covered by the standalone nested-result and private async-view source groups
(`examples/async_imports/NestedResultsFunctions.gsx` and
`NestedResultsView.gsx`) with native and actual Solid-bridge Wasm evidence.

Local synchronous GSX helpers may call imported helpers only when every
parameter and result is `i64`, `bool` or a nominal fieldless enum. The compiler recursively checks nested
call, binary and conditional expressions and emits the imported module call
directly; text and record imported calls remain rejected in local sync
helpers. `examples/async_imports/SyncScalar.gsx` and
`tests/async_sync_imported_scalar.py` provide the source-backed native/Wasm
proof. These bounded conversions do not add nested public RPC codecs: public
server nested arguments/results, actions and collection profiles remain
outside this slice.

The enum extension reuses this direct typed call emitter. `SyncEnum.gsx` calls
ordinary Goose helpers with nested enum results and enum arguments producing
boolean/integer results. The unified native/Wasm test rejects a distinct enum
at the imported signature and preserves prior generated output.

Inline enums in standalone function inputs have no separate Goose type
declaration in generated modules. Their local helper parameters, results and
literals therefore use the existing ordinal representation, with checked frame
adapters and exact nominal source typing. Imported Goose enums keep their
native nominal helper types. The mixed-argument native/Wasm proof is
`examples/async/InlineEnumHelpers.gsx` and
`tests/async_inline_enum_helpers.py`; inline enum UI state remains unqualified.
Duplicate inline declarations are a separate parser-diagnostic gap.

### Ordered synchronous helper locals

Defined synchronous helpers preserve nominal fieldless enum parameters and
results. Async frame calls use generated adapters to validate ordinal inputs,
construct typed Goose members and convert typed enum results back into frame
cells. Direct component memo calls use the ordinary typed helper. No frame,
state or RPC ABI changes are involved. Empty enums in any parsed function
signature reject with source-located GANDR-M004; unused empty declarations are
still allowed. `examples/async_imports/SyncEnum.gsx`, `SyncEnumView.gsx` and
`tests/async_sync_enum_helpers.py` exercise two waits, bool/text/scalar helpers,
zero-argument enum results, native/Wasm owner completion and nominal rejection.

Reuse review December22: consulted
[Awesome Goose](https://github.com/carabistouflette/awesome-goose) and
[Goose Index](https://github.com/safdafang/goose-index). This is an adapter between
Gandr's existing expression types and its ordinal frame representation; reuse
the compiler's nominal enum metadata and validity rules. No external runtime
library is needed, and the richer imported-helper boundary remains separate.

Local synchronous helpers in an async-profile GSX input support scalar/text
locals, not record construction or record-member operations. Such use now
reports the authored operation instead of entering unsupported code generation.
Keep the helper scalar, or use the existing async helper lowering for its
owned record values. The [invalid/correct source pair](../../examples/tooling/sync-helper-diagnostics/Invalid.gsx)
and `tests/sync_record_helper_rejection.py` cover the repair and private server
source provenance. This restriction does not describe ordinary imported Goose
function bodies, which use the separate checked value-conversion bridge.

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


Correction to the mutable-initializer investigation: the original large
fixture failed with activation-stack exhaustion, while a separate minimal
native/Wasm `var value = await fetchNumber(id)` program passes. That failure is
not evidence that the lowering shape itself is broken, and no Goose defect is
established. The separate initializer/snapshot/mutation proof passes, and explicitly awaited
integer initialization is supported. Unawaited mutable initialization remains
rejected. Accumulator, eager-start and rich-result regressions remain required.

## Count/range expression parsing — December23

Async `for` bounds now reuse the shared expression parser. The postfix parser
leaves the two-dot range delimiter to the enclosing loop instead of treating it
as a member read. This removes the separate range scanner and literal/name-only
bound parser while retaining ordinary single-dot member expressions. Both
endpoints must still lower to `i64`. A mutable scalar limit is copied to a private bound cell
in its generated frame, so a body write to the original limit cannot change
the remaining iteration count. Other bounds reuse their stable cached values
without growing the frame. The public task and serialized-state
contracts are unchanged.

Direct endpoints evaluate left to right and retain their resolved values across
body waits. Named immutable calls may have started before the loop and can
resolve in either order. Existing loop readiness, iteration draining and
cancellation own those values; this does not reevaluate bounds like a `while`
condition. Reuse the current compiler and canonical task/frame runtime rather
than a second iterator or scheduling library; the current Awesome Goose and
Goose Index inventory offers no replacement for this compiler-specific lowering.
See [the authored source](../../examples/async/AsyncLoopBounds.gsx) and
[focused proof](../../tests/async_loop_bounds.py).

Pinned Goose confirms one-time mutable bound evaluation: changing a count of
three to zero inside its body still produces three iterations. The earlier
Gandr lowering reused that mutable source slot and produced one. Count and
range loop continuation now reads the private bound cell captured at entry;
nested loop resets and cooperative suspension retain the existing frame rules.
The reproducer and prior result are retained under
`build/dec23-release/B004/goose-mutable-bound.log` and
`build/dec23-release/B004/mutable-bound-probe.log`.

### Integer multiplication assignment — December26

Mutable integer locals and declared integer record leaves also accept `*=`.
This shares `+=`/`-=` readiness and the existing nested `replace_member` chain;
an async record RHS still requires explicit `await`. Scalar/record snapshots
remain values, and noninteger compound targets reject. Source examples:
`examples/async_records/Multiply.gsx` and
`examples/reactivity/CompoundMultiply.gsx`. One native/executed O2 Wasm trace
checks awaited and immediate updates, queued signal targets, sequential draft
writes and retained whole-record snapshots (`tests/compound_multiply.py`).
This adds no division/modulo compound operation, new owner/runtime API or
stronger overflow contract. Both Goose ecosystem directories were consulted;
reuse the compiler's arithmetic AST and canonical async-values copy-on-write
implementation instead of an external numeric or ownership adapter.

### Integer division and remainder assignment — December31

Mutable i64 locals and integer leaves of mutable records also accept `/=` and
`%=`. They reuse the same explicit-await/readiness policy and nested
copy-on-write path as the earlier compound operators. Division by zero and
`i64::MIN / -1` (including the corresponding remainder case) stop with the
existing `INVALID` failure before mutation. Non-i64, immutable and mismatched targets remain rejected. Async record-field
right-hand sides still require `await`; scalar readiness retains the earlier
compound-assignment policy. The focused proof is
`tests/async_mutable_updates.py`, with source in
`examples/async_records/MutableUpdates.gsx`; native and executed O2 Wasm agree
on positive scalar/nested updates and the nested invalid guard. This remains a
bounded integer operation increment: no general overflow guarantee, recovery API,
general mutable store or new runtime/owner contract is added.

December26 parser convenience: ordinary function calls and async/component
parameter lists accept an optional final comma. For example,
`async fn total(id:i64,) -> i64 { return id; }` and `total(2,)` retain the same
arity and generated model as the no-comma forms. This does not change single-
operand intrinsic syntax, callback type syntax or async ownership. The typed-
local native/O2 test additionally compares both generated forms byte-for-byte.


## Checked async division and modulo

Defined async functions accept i64 `/` and `%` after both operands are ready.
`/` follows Goose truncation toward zero; `%` follows Goose Euclidean modulo
(nonnegative result): `-9 / 4 == -2`, `-9 % 4 == 3`. They are not a truncating
quotient/remainder pair. Pinned Goose supplies these operations directly;
`std.rem` is a separate ordinary Goose helper, not new GSX syntax.

A literal divisor `0` or `-0` is rejected at the divisor after type checking.
A dynamic zero divisor or the pair `i64::MIN, -1` for either operator stops the
owned program with `FAILED/INVALID` before arithmetic, cancelling held tasks.
Logical expressions retain lazy branch evaluation, so an unselected dynamic
division does not fail. This is a checked arithmetic slice, not general trap
recovery, exception handling, `/=` or `%=`. Pure synchronous helpers retain their
prior exclusion. No frame, task, wire or schema format changes.

[Division.gsx](../../examples/async/Division.gsx) and
`tests/async_division.py` cover signed results, lazy zero, both invalid pairs,
awaited readiness and late held-token rejection in one native/O2 Wasm trace.
Three small rejection cases preserve previous generated output. Qualification
is standalone scalar async; no new browser, HTTP or multi-owner claim is made.
