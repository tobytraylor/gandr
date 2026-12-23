# Typed adapter resource contracts

This is the first bounded B050 slice for synchronous, server-side adapter
resources. It is a compiler contract for values whose lifetime must be closed;
it is not a general borrow checker, a replacement for ordinary Goose values, or
an async resource API.

## Authoring form

The adapter is an ordinary Goose module imported normally. The GSX file declares
the contract that gives the imported operations a nominal resource identity:

```gsx
import http from "./http";

resource ResponseBody {
    issuer http::response_body() -> ResponseBody;
    inspect http::content_length(ResponseBody) -> i64;
    consume http::read(ResponseBody) -> i64;
    cleanup http::close(ResponseBody) -> bool;
}

fn Page() {
    let body = http::response_body();
    let value = http::read(body);
    return <p>{value}</p>;
}
```

The compiler resolves each operation against the explicitly imported adapter.
There is no `import native` syntax and no implicit module-name lookup. The
issuer must return the declared nominal resource, `inspect` and `consume`
currently return `i64` or `bool`, and `cleanup` returns `bool`. `inspect` is a
read-only scalar operation and does not consume the handle. Duplicate operation
declarations and unknown or mismatched adapter operations are rejected.

Two nominal contracts may not reuse the same zero-argument issuer operation. An
ordinary Goose call such as `http::response_body()` has no authoring information
that could select which nominal resource it should produce. Consume and cleanup
dispatch instead uses the argument's actual nominal handle, not declaration
order. A shared adapter operation can therefore serve multiple contracts when
its typed handle argument selects the contract. Goose arity overloads are also
valid: an issuer with zero arguments and a consume operation with one nominal
handle argument are distinct calls. A consume and cleanup declaration cannot
share the same module, operation name and parameter because that call would not
identify a role; the compiler reports this ambiguous role rather than choosing
one.

For example, the source-backed `tests/fixtures/resource-contract/SharedFirst.gsx`
and `SharedSecond.gsx` fixtures declare `shared::read(FirstBody)` and
`shared::read(SecondBody)` against the same ordinary `shared::read` adapter
operation. Both declaration orders compile and execute natively and as Wasm;
the nominal argument selects the correct handle. This remains a synchronous
native authoring example, not a borrowed or transferable resource API.

Only direct synchronous `let` initializers are supported in this slice. A
resource handle can be copied as an alias, but every alias refers to the same
compiler-tracked identity. A second acquisition of the same contract, a
duplicate consume, inspection after consume, passing a handle to an unknown operation, returning it,
placing it in a signal/prop/rendered value, or crossing an async/client
boundary is rejected. Resource declarations must precede component bodies.

## Lifetime and generated state

Resource handles live in a transient server initialization scope. They are not
fields in `State`, serialized into resumable images, imported into browser Wasm,
or retained by signals and events. A consumed result is copied into ordinary
state before the transient handle is released.

Acquisition follows source evaluation order. At scope exit, unconsumed handles
are cleaned up in reverse acquisition order. Cleanup attempts continue for all
remaining handles even if one returns `false`; the aggregate failure is then
reported to the owner. A consumed handle is not cleaned up a second time.
Aliases share the acquired handle identity, so compiler analysis reports one
pending cleanup per unconsumed identity rather than one per alias binding.

Generated models expose an internal checked initializer, `try_initial()`. Native
request rendering uses it and returns HTTP 500 when unused-handle cleanup
fails. Static export checks the same result before promoting its staging
directory, so a failed prerender leaves the previous static output intact.
Normal check/build compiles the adapter but does not execute it; explicit
prerender is the operation that performs initialization and cleanup.

Resource pages are marked server-only and do not receive an interactive browser
model or activation state. Pages with events, effects, keyed state, async
signals, or other resumable behavior are rejected rather than silently emitting
an inert client.

## Dependency provenance

The imported adapter's resolved source path and hash remain part of the route's
dependency closure. An adapter-only edit invalidates the affected generated
route through the normal build path; no manual copying into a generated output
directory is required. This keeps ordinary `gandr check`, `gandr build`,
`gandr export`, and development builds on the same source/import mechanism.

## Current bounds

The accepted slice is deliberately narrow:

- synchronous server initialization only;
- one acquisition per contract per generated page;
- at most eight acquired contracts per generated page;
- sixteen tracked bindings per nominal contract during analysis (foreign
  contracts use bounded analysis scratch and do not reduce that allowance);
- `i64` or `bool` consume results;
- `i64` or `bool` non-consuming inspect results;
- bounded transient scope with reverse cleanup;
- native server and selected SSG only.

General borrowing/transfer semantics, general resource result types, persistent
resources, browser adapters, async ownership, rollback, dynamic children, collections, richer failure values, and branch-merged
ownership remain open B050 work. Conditional or composed resource operations are
rejected with an actionable diagnostic rather than guessed branch ownership. The implementation must not
be described as universal linear or lifetime checking.

## Reuse review

The standing discovery sources were consulted: [Awesome Goose](https://github.com/carabistouflette/awesome-goose)
and its [searchable directory](https://carabistouflette.github.io/awesome-goose/),
plus [Goose Index](https://github.com/safdafang/goose-index) and its
[searchable directory](https://safdafang.github.io/goose-index/). These indexes
are discovery references, not proof of compatibility. No candidate was found
that supplies this exact compiler-checked nominal resource contract and GSX
lowering boundary. Existing adapter libraries may still provide the underlying
HTTP/database operation implementations; they should be evaluated separately
for compiler pin, native dependencies, license, and cleanup semantics before
reuse. Gandr's contract layer should remain independent of any one adapter.

Focused evidence lives in `tests/resource_inspect.py`,
`tests/resource_contracts.py`,
`tests/resource_contract_http.py`, and `tests/resource_contract_cli.py`.

Native/Wasm traps from an adapter are not caught application failures. Issuers
and consuming operations must satisfy the declared adapter contract; this slice
does not encode acquisition errors or roll back arbitrary external operations.


## Native adapter dependencies

Native adapters may use ordinary relative helper-package imports in their
leading header. The compiler captures and hashes that transitive closure for
native generation and incremental rebuilds. Namespace declarations/aliases and
the pinned Goose standard-library import names are accepted in that header;
unsupported import syntax rejects explicitly rather than guessing a package.
Relative cycles, conflicting aliases and using one package in both native-only
and portable roles reject. Native-only helpers stay out of browser imports.

The focused CLI proof changes only a helper's result from 42 to 84, rebuilds
without deleting caches, and checks both prerender and explicit static export.
A subsequent cleanup failure retains the previous successful output. This
extends native adapter dependency tracking; it does not make native adapters
available in browser Wasm or add async resource ownership.
