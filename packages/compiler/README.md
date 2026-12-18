# GSX compiler in Goose

Gandr's compiler is ordinary Goose. It lowers supported GSX profiles to Goose
for native rendering and browser Wasm, and contains the native language server.
Solid 2.0 guides the high-level behavior; Leptos guides Wasm engineering.

- [gsxc.goose](gsxc.goose): CLI entry, profile selection and compiler orchestration.
- [common.goose](common.goose): shared types, text storage and diagnostics.
- [emit.goose](emit.goose), [async.goose](async.goose), [async_view.goose](async_view.goose): model and async lowering.
- [server_functions.goose](server_functions.goose): server/browser split and RPC codecs.
- [routes.goose](routes.goose): filesystem routing and content provenance.
- [lsp.goose](lsp.goose): compiler-owned editor analysis.
- [bindings.goose](bindings.goose): selected browser IDL bindings generator.

Contributor entry points are `scripts/gsxc`, `scripts/gsroutes` and `scripts/gbind`;
they bootstrap native tools into ignored `build/` outputs. Reusable runtimes
live in [../runtime](../runtime), browser capabilities in [../browser](../browser),
and website assembly in [../../website](../../website).

See the [compiler reference](../../docs/reference/compiler.md),
[capability/compatibility ledger](../../docs/design/solid-compatibility.md) and
[root introduction](../../README.md) for current supported contracts and limits.
Compiler profiles are bounded slices; they are not interchangeable feature
supersets or a claim of complete Solid compatibility. Source-backed examples
and the relevant native/Wasm/browser proofs accompany implementation changes.
