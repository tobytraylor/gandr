---
title: "Head and metadata / Gandr"
description: "Author static document information with Title and Meta components."
eyebrow: "BUILDING APPS"
---

# Head and metadata

Author static document information with Title and Meta components.

## Component-authored head data
Title and Meta are built-in static GSX components. The compiler extracts their information into a separate native head fragment, without body placeholders. File-route titles and descriptions use that compiled metadata.

## Identity and ordering
Later declarations win for the supported identities. Meta entries are identified by name or property. Values are escaped when serialized into the document head.

## Content pages
Markdown frontmatter is a typed input to its GSX layout. The layout can use page metadata in Title, Meta and visible content. Missing, unknown or invalid required fields fail the content build with source locations.

## Limits and example
Reactive metadata, restoration on disposal and richer route/head registries remain unimplemented. See [Title / Meta reference](../../reference/head.md) and the [routing example](../routing.md).
