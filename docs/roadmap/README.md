# Roadmap item authoring

Each pending backlog item has one independently readable Markdown file named
`Bnnn.md`. The canonical checkbox/status remains in `docs/design/burndown.md`;
release phase and category remain in `website/roadmap/roadmap_catalog.goose`.
Completed files can remain here as filesystem history, but are not published.

Use the existing Markdown frontmatter fields `title`, `description`, and
`eyebrow`, followed by a heading containing the stable B-number. Keep the
description concise. Each article should explain:

- What remains, including the useful foundation that already exists.
- The practical authoring or workflow impact, with a concrete example.
- Observable completion checks and relevant design references.

Label unimplemented syntax as a proposal. If spelling or semantics are undecided,
say so beside the illustration. Existing syntax in a proposed wider context is
not a new working feature. Infrastructure and research items should say when no
application syntax change is planned and show a useful workflow or scenario
instead of inventing an API. Do not attach live-preview or compilation-success
metadata to proposal fences.

Pages are selected from canonical pending statuses at build time. Their generated
frontmatter may additionally carry status, milestone, category, and an index
link for the website layout; those values are not independently authored here.

The [generator and publication contract](../design/roadmap-item-pages.md) records
link handling, source provenance, stale-page cleanup and verification.
