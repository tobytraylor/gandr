# Example source-input verification

B001 profile plans are the canonical declared-input contract shared by
example builders and publication. The first built-in plans are
`bool-callbacks` (`wasm-browser`) and `async-refresh` (`wasm-host`). The JSON
contains format 1, profile configuration, required test IDs, and
`sourceInputs` records with `role`, repository-relative `path`, and SHA-256.
It also contains `coverage: "declared-source-inputs"`.

The footprint is deliberately conservative rather than a complete import
closure. It includes direct authored inputs, the applicable build script and
harness, and bounded recursive roots covering `src/compiler`, `src/lib`,
`src/runtime/tasks`, and `src/browser` (including hidden files). The Goose
library enforces safe relative paths and limits of depth 8, 256 directories,
2048 files, and 2 MiB of declared source bytes. These bounds are part of this
first-slice contract and produce diagnostics when exceeded.

`gsexamples --verification-plan PROFILE` emits one canonical JSON document and
does not load the catalog, receipts, or publication outputs. The output uses
one newline and no extra stdout text. The validator checks the trusted profile,
every input role/path/hash, exact set membership, and canonical serialization;
duplicate keys and unknown fields are rejected by canonical re-emission. This
is a JSON contract for the built-in profiles, not yet a general plugin or
user-configurable dependency system.

Receipt version 2 may identify either built-in profile. It independently hashes
and validates its `sourcePlan` through the Goose profile library, requires the
receipt source to equal the plan entry, requires the exact canonical test set,
and requires artifact paths for the generated manifest, namespaced Goose
module, client module, and public Wasm. Version 1 receipts remain accepted as
legacy limited-coverage evidence; they are not upgraded or treated as v2
source-plan evidence. Unknown v2 profile IDs are rejected.

The native fixture in `tests/fixtures/source_input_profiles.goose` and its
Python orchestration test build normal and ASan/UBSan binaries and store all
logs, plans, and hashes under `build/source_input_profiles`.

The BoolCallbacks builder and refresh builder capture the plan before compiling
and publish an unchanged `source-inputs.json` only after successful work and a
second identical emission. The marker is not a test result. Their real harnesses
consume the generated public Wasm, assert the canonical observation set, recheck
the marker/input plan and publish v2 receipts only after success. Additional
hashed fixture artifacts are allowed; duplicate artifact paths are rejected.
The refresh dependent fixture is fixed secondary test specialization; it is not
a public component profile or a general configurable pipeline.

The website labels v2 evidence `declared-source-inputs`; legacy v1 is labeled
`primary-source-and-listed-artifacts`. The two canonical profile catalog entries
require v2 when a receipt exists. Missing receipts remain explicitly unverified;
stale or invalid receipts fail publication rather than silently downgrading.

Run `npm test -- --source-inputs-only`, `npm test -- --bool-callbacks-only`
and `npm test -- --refresh-only`. The first group includes native ASan/UBSan
plan tests. `python3 tests/source_input_receipts.py --sanitize` additionally
instruments the actual Goose publisher and validator. Leak checking is disabled.
This is selected built-in profile coverage, not a general import graph, toolchain
reproducibility guarantee, cryptographic attestation of an untrusted harness or
complete B001 example association.

## Auth application profile (B176)

`auth-application` declares the actual GSX application, private server and auth
worker/transport dependencies, build scripts, and context fixtures. Its builder
records source inputs before and after compilation. The browser harness requires
the generated native context suspension proof, actual HTTP/cookie/disconnect
checks, matching served Wasm and Chromium/Firefox application/source assertions.
Only then does it write the canonical v2 receipt. This adds selected application
coverage; it does not establish a complete import closure or production auth.

## Application examples and local bootstrap — December16

Eleven additional version2 profiles associate the actual modules, generated
messages, reset/record/enum callbacks, nested values, keyed checkbox, indexed
draft, async checkbox/choice and record-effect sources with native fixtures and
Chromium/Firefox checks. `scripts/build-application-examples.py` executes each
source's focused proof, produces completed native state/HTML and its matching
client Wasm, and guards the exact source-input plan before publishing a fixture.
`tests/application_features_browser.mjs` consumes those artifacts on fixed5589
and publishes only after its mandatory native-proof/chromium-controls/
firefox-controls observations and the Goose receipt validator pass. A selected
`--profile ID` run remains focused; the default executes all eleven.

A fresh runtime preview is needed before refreshing canonical browser receipts.
Contributors may use `scripts/build-site.py --bootstrap-examples` for that step.
The Goose catalog generator's explicit `--bootstrap` mode suppresses per-example
receipt verification claims and labels the generated manifest `bootstrap`.
Native documentation outputs still require actual checked output. This mode does
not accept stale evidence as valid. Final publication uses the default strict
build after receipt refresh; `tests/example_verification.mjs` rejects a bootstrap
manifest. No authoring-source edits or temporary weakening of the validator are
needed to break the build/runtime/evidence cycle.
