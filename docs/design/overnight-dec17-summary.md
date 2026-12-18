# December 17 run summary

Work is wrapped up at the user's request. No worker assignments, builds or tests
remain active. The local development server remains available at
http://localhost:5575. No new backlog pickup is authorized by this checkpoint;
wait for the user's next instruction. Earlier open-ended work instructions are
superseded by this wrap-up.

## Repository and application boundaries

- Separated named core packages under `packages/` from optional first-party
  batteries under `extensions/`.
- Moved website-specific native composition to `website/host`, and website
  assembly/download generation to `website/buildtools` and `website/build.py`.
  Generic server transport and consumer hosts remain under `packages/server`.
- Updated imports, native sidecars, build/cache inputs, tool packaging and source
  provenance to match the actual owners. Public commands and existing URLs stay
  compatible. The move does not introduce a package registry or dependency solver.
- Realigned Learn/Reference and extension navigation with these boundaries.

## Language and runtime increments

- Independent conditional async signals: widened the bounded async-view behavior
  so an affected branch can change without discarding unrelated pending sibling
  work. Native, client-Wasm and actual browser proofs cover this increment; it
  does not complete general dynamic async ownership or reactive graphs.
- Nested record drafts: declared nested string/bool/integer leaves can be read
  and written in `update(record) { draft => ... }`, retaining staged publication
  and committed ordinary reads.
- Nested record effects: whole-record effects compare semantic values; scalar
  nested-field effects suppress apply when that selected value is unchanged.
  Dependencies remain whole-record, not general property subscriptions.
- Nested typed callbacks: child callbacks carry owned nested record snapshots
  into the parent's staged state. Nominal identity, no-op suppression and
  disposed-event rejection remain enforced.
- Ordinary Goose helper record results can include limited `u8[..N]` text fields
  alongside integers and booleans, with one helper call and checked owned UTF-8
  conversion. This is a bounded result bridge, not arbitrary foreign records;
  text-bearing record parameters and nested foreign fields remain unsupported.
- Added bounded `onFocus`/`onBlur` handlers in the synchronous default profile,
  using existing event staging and DOM publication.

## Developer tools and installation

- Expanded the compiler-owned LSP with component completion, typed property hover
  and definition navigation in its supported profile, plus thin VS Code query
  providers. Failed analysis produces valid typed empty query responses while
  retaining diagnostics. General profile coverage remains pending.
- Unknown-binding diagnostics now retain trustworthy source file, line,
  codepoint column and excerpt, including imported sources and CRLF/non-BMP cases.
- Fixed external filesystem-site `gandr check` roots to include the compiler's
  resolved Goose package declarations. A source-backed regression verifies an
  actual text-helper app through installed `new`, `check`, `build` and `export`.
- Refreshed the installed tool bundle. Its consumer execution PATH contains no
  Python or Node; those remain contributor-side tools where applicable.

## Static delivery, documentation and source publication

- Added build-captured `public/` assets to the filesystem-site profile for native
  serving and static export. Content-addressed immutable captures preserve a
  previously built executable's assets across failed subsequent builds. This
  complements the earlier per-route prerender slice; deployment adapters remain
  pending.
- Closed the bounded initial documentation/source-readiness items: standalone
  Learn/Reference Markdown, the guided Gandr by Example introduction, attributed
  Goose foundations, checked examples, private editor downloads and setup/license
  notes. No Git initialization, commit, push or remote publication occurred.
- Multi-file players choose Tree for folder hierarchies and List for files in one
  directory, retaining both controls and exact source selection.
- Added or updated actual examples, live previews, standalone documentation and
  feature descriptions for the new language increments. Source views use the
  compiled source inputs rather than copied display implementations.
- Applied and verified upstream Goose/Gandr formatting for authored sources.

## Worker isolation

Used disposable Git worktrees seeded from exact source manifests, with private
build outputs and uncommitted worker changes. The coordinator reviewed captured
baseline-relative deltas and integrated source-only packets with expected-before
hash checks. Workers did not commit, merge or push. Gandr's root Git metadata was
not modified. Workspace notes and the explicitly authorized BeyondGit handoff
are retained separately; BeyondGit's implementation report is external evidence,
not a Gandr runtime feature.

## Final evidence and limits

- Main listener: port 5575, PID 1837141, executable SHA-256
  `6bdf77218e1d9bb96e83cdb3481bfb63bd474d35176fca7df547c9ed102c53e5`.
  Identity and `/health` were verified at wrap-up.
- 256 routes, 126 source-backed examples, 902 exact unique route Source entries.
- Fresh installed bundle: 193 files verified; 99 current-source matches.
- Final formatting: 276 Goose and 371 GSX files pass.
- Final website build: 38 documentation examples pass; two explicitly skipped.
- Focused native, actual client-Wasm, installed-app and Chromium/Firefox checks
  pass for the relevant increments. Both staging and promoted main were checked.
- All 149 historical evidence files and seven pinned dependency files remain
  unchanged. `results/` remains immutable.
- No full regression suite, new precision benchmark or fresh strict all-example
  receipt publication is claimed. The site uses explicit bootstrap publication.

Publication reports are retained in `build/overnight-dec17/`, notably
`canonical-package-publication.json`, `core-publication.json`,
`nested-publication.json`, `callback-publication.json` and
`record-text-publication.json`.

Next proposed work, not started: B099 shared-module imports across async/server
inputs. Parent async, values/composition and module backlog items remain partial;
these completed increments do not close those broad areas.
