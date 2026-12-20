# Initial source publication review

Reviewed December17/18, 2026. This is a source-readiness review, not an SDK release,
production audit, full conformance run or permission to stage/commit/push.

## Layout

Keep the current monorepo boundaries. `packages/` owns the compiler, CLI, runtime,
server and browser integration. `extensions/` owns optional libraries. `website/`
is the dogfooding application; `docs/` and runnable `examples/` are explicit content
inputs. Contributor tools, fixtures, templates and editor support have their own
folders. See [repository layout](repository-layout.md) and
[CONTRIBUTING.md](../../CONTRIBUTING.md).

Each external benchmark project has its own Git repository beneath the sibling
`gandr-benchmarks/` grouping folder, enabling separate upstream pull requests.
This repository retains compact published data and its presentation, not runner
mechanics or browser recordings.

## Source hygiene and evidence

- Removed the generated root `plan.json` from the source set; preserved it under build/.
- Added local environment-file ignores and explicit byte preservation for
  historical results, pinned libraries, browser vendors and IDL inputs.
- Backed up the full results tree, verified its checksum and compared archive
  contents against the originals. Historical bytes were not rewritten.
- Excluded bulky development snapshots, native test binaries and benchmark traces.
  Published raw statistics and immutable manifests remain. See
  [evidence retention](evidence-retention.md) for the precise validation boundary.
- Reduced the proposed Git contents from731MiB to approximately11MiB. No native
  executables remain in that set; the largest binary is approximately0.65MiB.
- Scanned candidate files for common private-key/provider-token patterns with no
  matches. This limited scan is not a complete secret or security audit.

## Documentation and setup

Added contributor setup/workflow guidance, corrected broken current-file links,
replaced stale compiler-package documentation with current source/contracts, and
clarified that Node is used by verification invoked during the website build.
The website server and installed consumer command do not run Node. The site host
includes the SQLite examples, so it needs SQLite in addition to libuv; an app
without that extension does not acquire a SQLite dependency. Fixed native SQLite
discovery for common GNU multiarch and lib64 directory layouts.

The first Git publication is an unversioned checkpoint. The release roadmap starts
at0.1 Core Language, followed by0.2 Framework/Workflow,0.3 Extensions,0.4 Benchmarks
and Optimization, then1.0 Stabilizing. Proposals and later research stay separate.

## Qualification

Focused checks cover native compiler CLI, dependency pins, installed consumer
boundaries, diagnostic-guide packaging, installer/update/project SDK selection,
actual native SQLite queries and compact benchmark publication guards. Current
Goose/GSX formatting and active documentation-file links are checked. A filtered
source-copy build and native/browser checks qualify the updated website using
pinned external toolchains; their detailed outcomes are kept in
`build/prepush-review/`. The review does not claim a new-machine dependency
installation, a full test-suite run, fresh timing measurements, signed public
releases or cross-platform support.

## Before the actual push

Choose the remote and explicitly authorize staging/commit/push. Review the final
source list, retain the external archive/checksum for backup, and inspect the
first diff. The existing Linux installer is served locally; publishing a hosted
SDK release and adding host-specific CI remain separate release-engineering work.

Final qualification: the filtered source-copy `make build BOOTSTRAP_EXAMPLES=1`
passed (180.28s with recorded installed prerequisites). The final site build/link
passed;28 Chromium/Firefox observations cover the renumbered roadmap, exact Source/API
links, benchmark table and raw downloads.278 Goose and373 GSX formatting checks
pass. The candidate source set is2286 files/about10.52MiB with exactly one PNG
and no native executable; compact published benchmark data is retained. Removed
about8GiB of obsolete private duplicate results and regenerated outputs after
comparison, preserving original evidence and the verified external archive.
Main5575 serves the tested bundle; owned5590 is stopped. Detailed logs, source
inventories, failed attempts and review-summary.json are under build/prepush-review.

## December 19 final private push review

The user explicitly requested the final commit and push. The existing destination
is github.com/tobytraylor/gandr, verified empty and private. This operation keeps
that visibility; it does not publish a public SDK or change repository access.
The eligible source tree has2558 files/about14.7MB, with no executable, Wasm or
archive artifacts. Its only binary files are the supplied682KB logo and a9-byte
public-asset fixture. The largest text asset is the1.4MB pinned Three.js module.
Builds, toolchains, traces and logo-vector studies remain ignored; compact
benchmark JSON remains tracked. No matching high-confidence secret patterns
were found;330 Python files parse and25 changed/new JavaScript files syntax-check.
14 native compiler CLI checks, API links, changed Goose/GSX formatting and diff
whitespace checks pass. Focused browser outcomes are recorded under
build/final-push-review; this is not a new full-suite or performance run.

LICENSE remains Apache-2.0 for Gandr's original work. Website vendor MIT notices
are present. The selected private Graphics Experiments effects retain their
explicit unresolved public-distribution notice; settle that treatment before
making this repository public. No broader licensing grant is inferred here.

The user additionally requests uploading the SDK and canonical release notes.
CHANGELOG.md records0.1.0-beta.1. GitHub URL/authentication adaptation passes
local private/public transport fixtures and the existing real installation,
update,rollback,app-build and project-version proof. Final version assets and
beta installer channel stay in GitHub Releases; private repo authentication is
required until visibility is deliberately changed. Hosted proof follows upload.
