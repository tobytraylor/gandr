# Optional Pixi toolchain experiment

This is a locked Linux x64 host environment for evaluating Pixi, not a required
Gandr installer or a source-package manager. It supplies Python, GCC,
pkg-config and libuv. The pinned Goose native/Wasm compilers still come from the
checkout's `.tools` directory.

With Pixi installed, run from this directory:

```sh
pixi run --frozen python ../../../scripts/check-pixi-toolchain.py --starter
```

The probe verifies tools resolve inside the environment, compiles and runs a
Goose program linked to this environment's libuv, compiles browser Wasm and
builds an external starter in a path containing spaces. Its second starter
build must reuse all four stages. Results are recorded in
`results/pixi-toolchain-checks.json` at the repository root. Browser verification
is a separate test and requires the optional Playwright test tools.

This experiment has passed. It does not establish clean-machine installation,
cross-platform support or adoption of Pixi as Gandr's default toolchain manager.
