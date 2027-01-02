---
title: "Markdown templates / Gandr"
description: "Bounded content lowering through typed static GSX layouts."
eyebrow: "TOOLING REFERENCE"
---

# Markdown templates

Bounded content lowering through typed static GSX layouts.

## Frontmatter
A Markdown route requires a matching layout and a flat frontmatter block. The layout declares required string fields. Missing, duplicate, unknown or invalid fields fail the build with the Markdown source path and relevant layout information.

## Body and children
The body becomes the one required children placement in the static metadata template. Matching one-parameter GSX layouts can also wrap that template and use ordinary signals and handlers. The renderer supports headings, paragraphs, flat ordered and unordered lists, links, inline formatting and fenced code. Use `1.` for numbered items and indent continuation lines to the item text. Use leading and trailing pipes and a row of dashes for table headers. Keep the same number of cells on each row. Escape a literal pipe in a cell as `\|`. Raw HTML is escaped.

## Checked source examples
An explicit example directive inserts a registered source-display component. Displayed code comes from the actual checked input rather than a handwritten Markdown copy. Source views show the authored Markdown and its applicable GSX layout chain.

Place **Output** on its own line between two fenced or source-backed code blocks to show them in one card. Put any explanation before the first block or after the output.

## Limits
Folder-wide content catalogs, rich metadata and async route configuration are outside this profile. Synchronous Markdown with matched layouts can be exported or selected for [prerendering](../learn/building/rendering.md#choose-static-routes). A frontmatter block is still required; fields must be declared by a typed metadata template in the chain. See the [live Markdown example](../learn/routing.md) and [testing guide](../learn/building/testing.md).


## Required typed frontmatter

A GSX layout's metadata record may require `string`, `bool` and `i64` fields. Quote strings that resemble another type; write booleans as bare `true`/`false` and integers as bare decimal literals. The compiler checks each required field and substitutes typed values, so a boolean can control visibility and an integer can appear in text.

<!-- gandr:example {"ref":"ExampleTypedMetaPlayer"} -->

**`typed-meta.md`**

```markdown
---
title: "Typed frontmatter"
draft: true
order: 3
---

This page demonstrates typed Markdown metadata.
```


**`TypedMeta.gsx`**

```gsx
struct Meta { title: string, draft: bool, order: i64 }

fn Layout(children: Children, page: Meta) {
    return (
        <article data-draft={page.draft}>
            <h1>{page.order}: {page.title}</h1>
            <p hidden={!page.draft}>Draft content</p>
            {children}
        </article>
    );
}
```
<!-- /gandr:example -->

Quoted booleans/integers do not satisfy bool/i64 fields. Missing fields and malformed values fail at build time. Optional/default fields, null, dates, arrays and nested YAML are outside this content profile.
