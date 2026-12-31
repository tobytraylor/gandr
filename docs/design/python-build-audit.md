# Python build-tool inventory — December30

Background review requested by Toby; root independently checked the tracked-file
counts and selected references. Toby then authorized targeted cleanup: the
unused 91-line scripts/gandr_build.py was removed after another caller check.
No Goose rewrite, build, test suite or dependency migration was performed.

| Tracked first-party area | Python files |
| --- | ---: |
| tests | 401 |
| scripts | 104 |
| website | 28 |
| extensions | 16 |
| tools | 9 |
| examples | 7 |
| Total | 565 |

About 71% are tests. Counts record the inventory before cleanup, not active build execution
or shipped consumer requirements. Generated/vendor/tool environments are outside
this inventory. Static caller evidence cannot establish every script is needed
or every unreferenced script is safe to delete.

Current website Python is filesystem/process/publication orchestration around
doit and native Goose generators/compiler tools. Preserve that split; no measured
hot path or existing Goose package justifies replacing the whole orchestration
layer. Parser/lowering/codegen remain Goose. Installed native SDK consumer
builds are separate from contributor/release/verification Python.

Selected useful distinctions: build-reactor.py is a compatibility entry into
website/build.py; build-site.py executes website/buildtools/site.py, so do not
assume the wrappers necessarily reach one identical build path. Follow their
real CLI/release/docs callers before consolidation. Thin aliases may be worth
retiring deliberately, with low expected build-speed benefit by themselves.

Targeted follow-up completed: scripts/gandr_build.py has no executable
first-party callers in the searched launchers/manifests/scripts/website/tests/
examples/extensions/docs; its own source hash is not a caller. Historical
B082/B110 migration prose is reference material. Classify it as an unwired,
superseded legacy builder; removed under the follow-up authorization.
scripts/gandr_build_cache.py remains active in website/session,
sdk-download and isolated-preview orchestration plus cache tests.

The two site entrypoints are active with distinct scopes: build-site.py runs
route/page generation in website/buildtools/site.py; build-reactor.py invokes
full application assembly in website/build.py. Do not remove one as a duplicate
of the other based only on their names. The old builder was removed; no other
removal or migration is justified by this audit.

Full initial peer inventory/report: /tmp/gandr-python-build-audit/.

## Python outside website generation

| Responsibility | Representative entrypoints | Audience |
| --- | --- | --- |
| Compiler/toolchain bootstrap | scripts/compiler_bootstrap.py | Contributors |
| SDK/editor/release packaging | scripts/package-sdk-downloads.py, scripts/package-vscode.py | Release maintainers |
| Extension tooling | extensions/*/build.py and check scripts | Extension maintainers |
| Repository utilities | scripts/sync-ports.py, scripts/register-local-ports.py | Contributors |
| Profiling and performance tooling | scripts/profiling/observe_native.py, scripts/profiling/shared_builds.py | Maintainers |
| Regression execution | tests/*.py | Contributors/CI |

These are separate from the native installed Gandr command path. Contributor
packaging may require Python without imposing Python on application end users.
Static inventory is not a guarantee that every optional installed workflow has
been tested without Python.

Track conclusions and the removal under B367. Reuse SDK/community
capabilities when a measured small native rewrite has value; do not recreate
doit/process/archive functionality merely to eliminate a language from source.
