# Proposed 0.1 release contents

The next release would distribute the documented bounded language/SDK, not
completion of every pending core backlog item. The canonical release-note draft
is [CHANGELOG.md — Unreleased](../../CHANGELOG.md#unreleased). Its published
beta.1 entry remains unchanged. The final version, date and channel are still
unassigned. The artifact inventory below describes the December25 local
candidate `0.1.0-dev.fe676fa1dd61`; subsequent December26 candidates and their
separate evidence are recorded in the [release plan](release-plan.md#december26-development-batch).
The [project-root follow-up](sdk-project-root-workflow.md) fixes an installed
launcher dot-path failure found during manual review. The earlier expanded
`0.1.0-dev.678d9aecaa02` package and qualification remain historical.

Toby subsequently approved the [six-piece readiness pack](core-0.1-readiness-pack.md):
compact offline authoring/profile guidance, executable examples, a separate
qualified editor asset, compatibility/recovery/reporting instructions and a
clean-environment qualification summary. The new content-derived candidate
supersedes `0.1.0-dev.70e09f1d7a6b` for this expanded payload; the earlier evidence
and immutable archive remain intact.

## December31 source checkpoint

The source checkout has moved beyond those frozen SDK inventories. It now
contains the private job-free conditional owner with flush, bounded effects/
cleanup, static Children and independent prop seeds; conditional retirement/
capacity guards; checked arithmetic; and additional compiler/editor provenance,
scalar references and cancellation feedback. Bounded static export/deployment
validation and the landing-page updates also have focused source evidence.
See [the current burndown](burndown.md#current-01-ownership-collections-and-composition-status)
and the feature-specific B007/B084/B312 records for their tested limits.

This development window did not assemble a new SDK or VSIX, replace installed
defaults, update a download channel or deploy the website. Earlier candidate
qualifications remain tied to their exact artifacts and do not certify the
new source automatically. The next release review must freeze the selected
profile/support contract and qualify one newly matched candidate before
publication. No broader parent feature is closed by the source checkpoints.

## January 1 SDK preparation

The local SDK bundle inspected after source checkpoint `211dac5` is
`0.1.0-dev.61eb34f359df`. Its typed query codec and native worker host sources
match that checkout. Its formatter and routed-development overlay sources
predate the checkpoint. The Learn and Why Gandr changes belong to the website.

Source preflight passed 36 formatter checks across 767 authored GSX files,
native and optimized Wasm query parity, Chromium on-demand watch and
recovery, and both native worker hosts, including 17 routed prerender checks.
Project-root JSON diagnostics passed for both starter profiles. The offline
authoring guide describes those checks, keeps its relative links within the
shipped guide set, and has a compile-checked GSX example. Evidence is in
`build/sdk-preflight-211dac5/` and `build/website-rebuild-211dac5/pre-sdk-json/`.

For the next development candidate, use the supported single-root and
filesystem-site starters as the packaging check. Exercise the formatter,
machine-readable checks for both starters, requested-route watch and recovery,
typed query encoding and decoding, and the bounded worker host separately.
Keep private owner and CSS profiles labeled. Then qualify the same packaged
candidate outside this checkout, using the existing install, source, runtime,
browser and editor checks. Use the candidate's manifest and archive identity
for the evidence.

Generated destinations, reactive URL state and data preloading remain routing
work under [B348](../roadmap/B348.md) and [B017](../roadmap/B017.md). They can be
prioritized as one navigation batch independently of a development SDK refresh.

## Proposed downloadable artifacts

- **Versioned Linux SDK:** `gandr-linux-x86_64.tar.gz`, containing the matched tools, source/runtime closure, templates and notices described below.
- **Checksum metadata:** `SHA256SUMS` for that exact archive. The current candidate is unsigned; checksum verification is not signing.
- **Editor asset:** the qualified `gandr-gsx-0.0.12.vsix` is distributed separately with its SHA-256, without embedding a compiler or publishing to the Marketplace.
- **Release notes:** the selected dated/versioned CHANGELOG entry becomes the GitHub release body. A generated local copy of the current draft is `RELEASE-NOTES.md` beside the expanded candidate archive; it is not a second authored changelog. The earlier B085 draft remains historical.
- **Installer/channel metadata:** `install.sh` and the chosen channel's `latest` pointer are separate from the immutable version archive. Their final version/channel/base URL must be set deliberately. The current local proof installer uses a file distribution and is not ready to publish unchanged.

The expanded archive, checksum and sidecar qualification/notes/editor assets are
for the six-piece pack remain under
`build/dec25-release/readiness/downloads/0.1.0-dev.678d9aecaa02/`.
The corrected current SDK archive/checksum are under
`build/dec25-release/project-root-fix/downloads/0.1.0-dev.fe676fa1dd61/`;
its follow-up record separates the new launcher checks from earlier evidence
for byte-identical compiler/runtime/editor payloads.
No hosted release, channel update, repository visibility change or installed
default update is performed by preparing these notes.

## Actual SDK payload

The expanded candidate manifest lists 337 files plus the manifest itself:

- **Entry and version tools:** the `gandr` launcher, SDK shim/manager, VERSION marker and file/component manifest.
- **Compiled tools:** `gandr`, `gsxc`, `gsxfmt`, `gbind`, `gsroutes`, `module-check`, `site-build` and `sdk-manager`. Some are internal tools behind the application command, not additional public subcommands.
- **Pinned Goose toolchains:** native Goose v2026.6, Goose-to-Wasm v2026.6-10, matched standard libraries and the native compiler's support library.
- **Framework source closure:** compiler, formatting, highlighting, routing and runtime packages; selected CLI/native-server/browser support; matched generated browser bindings/IDL and vendored dependencies.
- **Starter assets:** minimal and filesystem-site templates, optional UI overlay assets and the optional Pixi template. The frozen candidate workflow proof covers minimal/filesystem-site projects; asset inclusion does not establish every optional template workflow.
- **Offline repair material:** 27 diagnostic Markdown guides. Five original component/reactive guide pairs passed rejected/corrected native execution using the prior installed candidate. This is not the full offline Learn/Reference website.
- **Authoring pack and examples:** SDK-root `AGENTS.md` and `SECURITY.md`, six compact `docs/` pages, and four executable `examples/` references. Their native and O2 Wasm semantics, real guide compilation, offline links and source hashes are checked against the expanded SDK. The older 309-file payload is otherwise unchanged except VERSION; prior repair-guide/runtime evidence remains attributable to its original candidate.
- **Selected optional source:** the prompts extension is included. Other repository batteries such as auth, database and i18n are not implicitly included just because the website demonstrates them.
- **Notices:** Gandr and component license files, NOTICE and pinned dependency provenance. Presence/hash checks do not substitute for final public-distribution review.

The archive does not contain the whole repository, every example, the full
documentation website, Node/Python, a newly packaged VS Code extension, or
every optional extension. Online/source documentation and website publication
remain separate deliverables. Consumer commands do not require Node/Python;
normal native C/libuv prerequisites remain.

## User-visible scope

The draft notes group the release around typed GSX and ordinary Goose helpers,
staged signals/memos and effects, bounded values/record/list operations,
dependency-driven async functions and static boundaries, selected typed server
calls/actions, and compiler/editor feedback. The SDK's normal app workflow
provides new/doctor/check/plan/build/dev and applicable filesystem-site export,
with project version pins and explicit update/rollback.

Each experimental compiler profile retains its own contract. Included compiler
and runtime source does not mean the default starter automatically supplies
every async/server/streaming host integration. No full Solid2 compatibility,
general dynamic reactive graph, unrestricted async ownership, production
auth/database/transport, cross-platform certification or measured LLM speedup
is claimed.

## Qualification and remaining decisions

The [readiness record](core-0.1-readiness-pack.md) links the expanded artifact identity,
local installation/update/rollback, relocated consumer builds/export/LSP,
native/O2 Wasm, Chromium/Firefox and malformed-state evidence. The release
contents index under `build/dec25-release/readiness/` binds the generated note draft
to that candidate, rather than claiming the final public release already exists.

Remaining B085 decisions are the next public immutable version/channel and
publication approval. Compatibility/recovery/reporting instructions and the
tested support boundary are prepared; GitHub private reporting still needs
enablement and verification for publication. The archive and notes must be finalized together for that decision;
an internal development candidate should not be silently relabeled as a stable
release.
