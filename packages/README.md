# Core packages

Named framework and developer-tool source packages live here. Applications
compile the modules required by their selected native/browser targets; this
folder is not an automatically included runtime or plugin engine.

- [compiler](compiler/README.md): Goose-written GSX parser, type checks, lowering, emitters and native language server.
- [cli](cli/README.md): native developer command, project scaffolding and process/build coordination.
- [runtime](runtime/README.md): shared tasks, streams, output and collection machinery.
- [server](server/README.md): generic native transport and application hosts.
- [browser](browser/README.md): browser capabilities and Wasm bridges.
- [routing](routing/README.md): path/query helpers and the pinned URL library.
- [highlight](highlight/README.md): reusable Goose/GSX/CSS source highlighting.
- [formatting](formatting/README.md): Goose-written GSX and CSS formatters.

Optional application batteries live under [extensions](../extensions/README.md).
Website composition belongs to [website](../website/README.md), and contributor
verification lives in [tools/verification](../tools/verification/README.md).
Cross-package integration tests remain in `tests/`; package-local conformance
programs and examples stay with their owners.

These physical source boundaries preserve existing namespaces and commands.
They do not introduce a package registry or another configuration format. See
[repository layout](../docs/design/repository-layout.md) and
[package/build integration direction](../docs/design/build-integrations.md).
