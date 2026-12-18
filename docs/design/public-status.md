# Public feature status and pending roadmap

The public contract changed December17: completed work stays in the filesystem
backlog; the website shows pending work and curated working capabilities.
Earlier B111/B116 fragment-delivery checks remain historical evidence in the
backlog, not claims about the current delivery path.

Canonical statuses and stable IDs live in `docs/design/burndown.md`.
`website/roadmap/roadmap_catalog.goose` owns pending phase/category placement.
The broader R01–R24 acceptance criteria and pending detailed burndown live at
`website/routes/(planning)/roadmap/details.gsx`, published as `/roadmap/details`.

`/features` is a curated, reader-facing summary of material capabilities.
`/roadmap` and its detail page list pending work only. Completed and cancelled
records remain in `docs/design/burndown.md` and generated build artifacts for
project history, but are not published as a second public archive. Curated capability descriptions live in `website/features/catalog.goose`;
status and detailed work notes come from the canonical backlog.

## Generation and delivery

`tools/capabilities.goose`, launched through `scripts/gscapabilities`, parses the
backlog and generates the GSX catalogs plus content-addressed historical detail
files under `build/site-capabilities`. These are build outputs; completed detail
files are not mounted as public HTTP assets.
Duplicate or malformed stable IDs fail generation. Status words are read from
titles and section declarations, rather than incidental mentions of partial row
updates or cancellation in historical notes.

The site build records source/output hashes and verifies them before publication.
Changes invalidate the affected page build. The native server does not expose a
completed-record asset endpoint or derive filesystem paths from request input.

Native HTML disclosures expose curated feature summaries immediately. This is
website presentation, not a new language construct or general fragment API.

Keep generated files immutable for a published server build. Restart after a
build so its native route table, cached assets and browser URLs agree. Saved
benchmark run artifacts are independent and must not be rewritten by this work.

## Verification

`tests/capability_generator.py` exercises independent input mutations, stable
IDs, statuses, escaping, content hashes and unchanged-output preservation.
The site checks verify pending-only roadmap publication, curated feature content,
internal links and source fidelity. The ordinary site checks retain release-gate
integrity.

## Reader-facing names

Features, Learn/Reference, teaching pages and extension documentation use feature
names and descriptive roadmap links, without work-item IDs or capability badges.
Stable identifiers belong on /roadmap and its detailed records and in internal
tracking/verification metadata. Source views continue to show exact authored
bytes; never rewrite code merely for presentation. Teaching-source comments use
descriptive wording as well. `python3 tests/public_copy.py` checks native rendered
reader text and links across the published areas while preserving roadmap IDs.
