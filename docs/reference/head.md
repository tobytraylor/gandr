---
title: "Title / Meta / Gandr"
description: "Built-in static document metadata extraction."
eyebrow: "COMPONENT REFERENCE"
---

# Title / Meta

Built-in static document metadata extraction.

## Title
A static Title declaration supplies the document title. The compiler emits it in the native head fragment rather than rendering a title node into the body. Later supported declarations replace earlier ones.

## Meta
Static Meta supports name or property identity and content. Values are escaped and duplicate identities use the final declaration. Reactive expressions and a complete runtime head registry are not implemented.

## Filesystem pages
Routes use compiled document metadata. Legacy filename.meta.json sidecars are rejected. Markdown layouts can read required typed frontmatter and pass static values into these components.

## Example and limits
The [Markdown routing example](../learn/routing.md) shows a real template-backed page. See [head and metadata](../learn/building/metadata.md); disposal restoration and richer head APIs are outside this profile.
