# Executable SDK reference projects

These four small references ship at `examples/` in the selected SDK. They use
its exact compiler, native/Wasm tools and framework closure. Consumer execution
requires Bash, coreutils and the documented C toolchain; no Python or Node.
They are profile-specific sources and native smoke runners, not complete
production server applications or automatically scaffolded async hosts.

From a copied or managed SDK, choose fresh outputs outside the SDK:

```sh
SDK=/absolute/path/to/selected/sdk
bash "$SDK/examples/run.sh" sync-signals /tmp/gandr-reference-sync
bash "$SDK/examples/run.sh" async-loading /tmp/gandr-reference-async
bash "$SDK/examples/run.sh" server-call /tmp/gandr-reference-server
bash "$SDK/examples/run.sh" action /tmp/gandr-reference-action
```

Replace the SDK path and choose new output paths on another attempt. The runner
refuses to overwrite existing traces or write inside the SDK. In a source
checkout, set `GANDR_RELEASE_SDK` to the candidate and run this directory's
`run.sh`. The runner compiles the copied source, executes its actual Goose
assertions and builds an O2 portable probe plus a separate O2 delivery client.
The template becomes `generated/probe.goose` with a root package import for
that selected SDK. Do not hand-edit generated code to repair application errors.

| Reference | Actual checked behavior | Profile inputs |
| --- | --- | --- |
| `sync-signals` | Committed reads, queued source write, memo settlement from 1/2 to 2/4 | Default GSX |
| `async-loading` | Two starts, result7, retained failure, recovery and stale completion rejection | Async-view + Functions + capabilities |
| `server-call` | Typed flat-record argument and in-process public server result17 then18 | Async-view + Functions + Server + capabilities |
| `action` | Committed argument1, busy suppression, newer edit2, result10, disposal and late rejection | Actions + Functions + Server + Backend |

The synchronous source also demonstrates an effect; its standalone model probe
checks scheduling/memos, not browser effect execution. The server probe uses the
native in-process dispatcher; it does not claim a live HTTP/RPC deployment.
The action's deterministic adapter models one explicit await and completion;
it is not a database or auth service.

`run.sh` shows the exact `bin/gsxc` commands for all profiles and the native and
Wasm compiler invocations. Normal `gandr check/build/dev` starters remain the
separate synchronous/filesystem-site workflow. Do not assume they automatically
supply hosts for every compiler profile.

`SOURCE-MANIFEST.json` records each authored file's bytes/hash. The enclosing
SDK manifest also covers the runner, these sources and all matched tools.
Contributor check `tests/release_examples.py` runs the same shipped shell
entrypoint without consumer Python/Node on PATH, checks the source-specific
manifest field/event layout and executes each portable O2 probe with exact
native stdout parity using the selected SDK's Wasm runtime. Browser execution
and live typed HTTP have their own qualification; this reference check does
not claim them.
