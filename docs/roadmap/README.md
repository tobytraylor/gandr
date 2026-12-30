# Roadmap item authoring

Each pending backlog item has one independently readable Markdown file named
`Bnnn.md`. The canonical checkbox/status remains in `docs/design/burndown.md`;
release phase and category remain in `website/roadmap/roadmap_catalog.goose`.
These files are reviewed on the filesystem or GitHub; they are not compiled
into the website. The public roadmap keeps concise summaries and GitHub links.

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

The website reads canonical statuses to select its concise overview. Proposal
bodies, generated article layouts and linked design documents are excluded from
website compilation and delivery. Referencing a backlog key links to its GitHub
Markdown file. Keep these source documents useful for filesystem review.

[Publication history and the current boundary](../design/roadmap-item-pages.md).
