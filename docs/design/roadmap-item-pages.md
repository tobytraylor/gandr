# Roadmap documents: filesystem and GitHub review

December29: Toby retired individual proposal/design publication from the website.
The concise `/roadmap` overview and Features comparison remain. Backlog keys
link to `https://github.com/tobytraylor/gandr/blob/main/docs/roadmap/Bnnn.md`;
design references likewise link to their repository files.

Canonical proposals and design notes stay in the repository. The public source
export excludes `docs/roadmap` and `docs/design`, and does not mount generated
item pages or embed a design-document asset table. The producer separately
observes `docs/design/burndown.md` for status changes. A prose-only backlog edit
need not change the public overview or trigger an application rebuild.

`tests/roadmap_item_pages.py` now checks summary/GitHub publication and stable
public outputs. `tests/website_source_project.py` checks the private export
boundary. The old layout, document-capture/link-rebasing machinery and its
obsolete tests have been removed from the active publication path.

## Historical individual-page implementation

The following records the previous implementation and its evidence, not the
current public contract.

# Individual roadmap articles

Pending backlog items are authored as standalone Markdown under
`docs/roadmap/Bnnn.md`. The checkbox and status in `burndown.md` remain canonical;
`website/roadmap/roadmap_catalog.goose` supplies the release phase and category.
The public index links to `/roadmap/Bnnn`. Completed and cancelled articles may
remain on disk but are not mounted as public pages.

An article explains the useful existing foundation, remaining behavior,
authoring or workflow impact, examples and observable completion checks.
Unsupported combinations and unsettled syntax are labeled beside the example.
Proposal fences are display content, not passing compilation examples or live
previews. See `docs/roadmap/README.md` for the authoring contract.

## Build and publication

The existing Goose capability generator validates every selected document before
changing published output. It derives typed metadata, records authored/output
SHA-256 values and writes changed pages under
`build/site-capabilities/roadmap-pages`. Repeated generation preserves unchanged
bytes and timestamps. Pruning uses only safe, previously recorded item filenames
that are absent from the new pending set.

The existing Markdown route mount and GSX layout render those generated pages.
No second Markdown renderer or application language is introduced. The existing
Awesome Goose and Goose Index review is recorded in
[the ecosystem inventory](ecosystem-integration-review.md); reuse the framework's
current typed Markdown/Children pipeline for this work. Community Markdown parser
reevaluation remains B300 rather than an incidental migration here.

Repository-relative design references become finite captured text assets with
source hashes; the website serves those captures without reading arbitrary
repository paths on request. Reference, extension and contributor links map to
their actual mounted URLs. The full burndown link maps to `/roadmap`; it is not
captured as a public completed-history asset. Fenced and inline code retain their
original example bytes during link rebasing. External HTTP(S) references,
including URLs ending in `.md`, remain external links; they are not fetched or
interpreted as repository-relative Markdown assets.

The contributor producer regenerates the capability output when roadmap articles
or referenced design documents change. Compilation and reload still use the
normal installed Gandr compiler watching its generated source project.

The obsolete `/roadmap/details` route was removed. Its R01–R24 source remains at
[the filesystem archive](archive/roadmap-details-retired.gsx).

## Verification

- `python3 tests/roadmap_item_pages.py`: real generation, typed production layout
  compilation, source hashes, exact example preservation, link rebasing,
  unchanged outputs, safe pruning and retention after failed validation.
- `python3 tests/capability_generator.py`: existing status/escaping/phase contracts.
- `node tests/roadmap_browser.mjs`: canonical pending index and hierarchy.
- `node tests/roadmap_articles_browser.mjs`: all published item responses,
  captured design bytes, exact representative examples, desktop/mobile layout,
  no-JavaScript navigation and retired/private route rejection.

Browser checks accept `GANDR_SITE_ORIGIN` for the reserved local candidate port.
They do not launch a server or run benchmark workloads.
