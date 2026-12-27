# Authoring guidance audit — December25

B001/B084 bounded follow-up authorized after the R001/R002 diagnostic repair.
The goal is to remove concrete misleading guidance before adding more language
features. This audits selected entry points, not every historical design note,
the entire remaining backlog or the readiness of a published SDK.

## Scope and authority

Read the quick start, Reference index, bindings/async/compiler references,
application development and selected async guide limits; compare their claims
with `packages/compiler/{gsxc,async,common}.goose`, the editor reference and its
profile design, `scripts/package-tool-dist.py`, and existing focused tests.
Native Goose v2026.6 and Goose-to-Wasm v2026.6-10 remain pinned. Source-compiler
capabilities can be newer than an installed immutable SDK; package qualification
and version selection remain distinct from reading current repository docs.

The documentation/source snapshots are recorded with compact test evidence in
`build/dec25-release/authoring-guidance-audit/qualification.json`. No new CLI,
language syntax, documentation parser, package migration or benchmark is part
of this audit. B355's broader priority/release-cut review remains open.

## Ranked findings and disposition

Rank reflects expected repair value and total effort, not measured LLM gains.

1. **Correct contradictory supported-language guidance — repaired under B001/B084.** `reference/bindings.md` still rejected all async mutable locals. The opening `reference/async.md` paragraph rejected compound record updates while later material and executed native/Wasm proofs admitted them. The async guide still imposed four arguments despite the eight-argument source and signature-sized frame implementation. Correct those claims, retain await/type/ownership/capacity limits, and link to the actual mutable/compound/enum/many-argument sources. Value: prevent an author from rejecting working syntax or inventing workarounds. Cost/risk: small documentation changes backed by existing runtime tests; no compiler widening.
2. **Correct compiler/editor discovery summaries — repaired under B001/B084.** `reference/compiler.md` described only the original five repair codes and said definitions, references and async analysis were absent; the application development guide repeated the old LSP subset. Point to the existing diagnostic contract, returned `help.path`, current editor query/profile limits and actual CLI flags. Add a compact profile-selection list so standalone functions, async views, actions and collections are not treated as interchangeable. Value: route an author to the tools and checks already available. Cost/risk: small documentation alignment, with editor/profile checks; retain source-versus-installed-version distinctions.
3. **Broader offline learning material in an SDK — candidate parked for B355.** The package allowlist ships `framework/docs/diagnostics`, not a complete Learn/Reference tree. The installed repair-guide path is real, but general offline profile documentation cannot be assumed present. Before changing packaging, define a small useful document/source-link closure, version identity, validation and manifest-size budget. Prefer existing Markdown and package machinery; a new guide command or embedded documentation system is not justified by this audit. Potential value: high for disconnected/version-matched agent work; cost/risk: packaging, relocatable links and executable-example qualification, not just copying one page. No adoption or new release gate.
4. **Faster checks require a measured repeated-work target — B045 review candidate.** Existing `gandr check`, stage reports, profile-aware analysis and resident page compilation already provide feedback paths. Inspect one representative edit/check trace and its existing input/output identities before proposing interface caches or affected-test selection. Potential value: recurring feedback savings; confidence/effort: unresolved until redundant work is identified. No benchmark campaign, performance claim or dependency adoption is authorized here.
5. **Broader executable associations and drift prevention — B001 remaining work.** Existing Goose documentation extraction, source-linked regions, repair-guide checks, API-link checks and capability tests are the canonical mechanisms. Prefer associating high-use reference claims with those receipts over adding a second parser or tests that merely search for prose. General ownership/profile coverage and historical notes remain partial. Value: sustain accuracy after implementation changes; cost/risk: grows with the selected source/profile closure. This audit does not claim repository-wide verified documentation.

## Repairs and checks

The repaired claims are in `docs/reference/bindings.md`,
`docs/reference/async.md`, `docs/reference/compiler.md`,
`docs/learn/concepts/async.md` and `docs/learn/building/development.md`.
No displayed source fence was rewritten. Runtime claims use the real examples
and their existing tests rather than new handwritten tutorial code.

Qualification uses API-link/navigation checks, native/O2 Wasm mutable-update,
compound-record and many-argument proofs, and compiler-owned async editor
profile analysis. These establish the selected corrections; they do not
publish a website, replace an SDK, time agent repair loops or complete B001,
B084 or B355.

## Reuse and stopping rule

The existing Awesome Goose and Goose Index review found command-fixture and
editor integrations, not an alternative source of Gandr's profile contracts.
Reuse the compiler/guide registry, canonical Reference pages, Goose-owned
documentation tooling and existing test receipts. General library adoption is
not needed to repair these contradictions; the candidates in the
[LLM-first review](llm-first-release-review.md) remain research-only.

Stop after the selected claims and links match the current checked contracts.
The next proposed task is B355's concrete **0.1 release cut-line review**:
classify current core backlog gaps as release blockers, optional improvements,
already covered or later work, then produce a short ordered queue for Toby.
Do not silently turn the offline-docs or incrementality candidates above into
implementation work.
