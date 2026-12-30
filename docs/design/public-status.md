# Public feature status and pending roadmap

The public contract changed December17: completed work stays in the filesystem
backlog; the website shows pending work and curated working capabilities.
Earlier B111/B116 fragment-delivery checks remain historical evidence in the
backlog, not claims about the current delivery path.

Canonical statuses and stable IDs live in `docs/design/burndown.md`.
`website/roadmap/roadmap_catalog.goose` owns pending phase/category placement.
The retired R01–R24 source stays at
`docs/design/archive/roadmap-details-retired.gsx`; `/roadmap/details` is retired.

`/features` is a curated, reader-facing summary of material capabilities.
`/roadmap` lists concise pending work only; proposal links open GitHub.
Individual proposal pages and captured design documents were removed from site
publication on December29. Completed and cancelled
records remain in `docs/design/burndown.md` and generated build artifacts for
project history, but are not published as a second public archive. Curated capability descriptions live in `website/features/catalog.goose`;
status and detailed work notes come from the canonical backlog.

## Core working/pending comparison

The Features page also compares the working and pending portions of partial
core areas under review for the first two releases. It omits later framework,
extension and optimization work. Each row states its supported build profile,
links to descriptive GitHub backlog topics, and separates **Works now** from
**Pending core work**. This comparison does not finalize the release split or
mark a broad parent complete.

Working code is read directly from canonical source files into native disclosure
panels. The generation manifest records their hashes; website publication checks
those files again. No copied source snapshots or preview applications are added.
Pending panels distinguish an actual default-profile rejection from plain-text
behavior scenarios whose API has not been selected. The focused Features check
verifies the rejection, exact displayed sources, labels and responsive layout
without a complete website rebuild.

## Generation and delivery

`tools/capabilities.goose`, launched through `scripts/gscapabilities`, parses the
backlog and generates the GSX catalogs plus content-addressed historical detail
files under `build/site-capabilities`. Private historical outputs are not
exported to the website. Only `listing.gsx`, `roadmap.gsx` and the small Source
helper module enter its public source project. Design and proposal Markdown
stay outside that export.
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
