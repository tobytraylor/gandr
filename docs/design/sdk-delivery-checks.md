# SDK delivery checks use the Learning sources

The SDK ships the compiler, CLI, toolchains, framework closure, offline guides
and scaffold templates. It no longer maintains a second set of teaching apps
under `examples/release` or ships a separate `examples/run.sh` curriculum.
Browse [Learn](../learn/index.md) and its canonical source projects instead.

The contributor check selects four of those same sources in
`tests/sdk_reference_cases.py`: the introductory Counter, Loading/Errored,
typed record server arguments and the optimistic action. It copies their exact
bytes into temporary test projects and compiles with the selected installed SDK.
Delivery-only assertions and the shell runner live under tests, not in a
separate example source fork. Changing a source changes the recorded input hash.

Run explicitly with a selected SDK:

```sh
GANDR_RELEASE_SDK=/absolute/path/to/sdk python3 tests/release_examples.py
```

The contributor coordinator uses Python/Node. The native build/run commands
are executed with neither on their PATH; Node subsequently executes the O2
probe to compare exact stdout. This checks delivery without claiming a browser
or live HTTP/RPC qualification. The opt-in clean Ubuntu check mounts a small
prepared canonical-case payload separately from the SDK, with no repository
mount, rather than requiring shipped duplicate reference apps.

The ordinary learner workflow remains project-root `gandr check`, `gandr build`
and `gandr dev --watch` for supported scaffold profiles. These delivery probes
are not alternative application starters or installer lifecycle hooks.
