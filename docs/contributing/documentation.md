---
title: "Contributing documentation / Gandr"
description: "Write complete repository Markdown and generate checked website examples from its code."
eyebrow: "CONTRIBUTING"
---

# Contributing documentation

This guide is for contributors to Gandr’s documentation website. The extraction,
verification and Code/Preview publication described here belong to this
repository’s build; they are not required to author a Gandr application.
The underlying documentation tools are reusable, but the installed application
SDK does not currently expose this website pipeline as an app command.

Documentation is ordinary Markdown under `docs/`. Headings, explanations, links,
code and expected output are readable directly in the repository. The website
applies its GSX layout and enhances selected example regions.

The current website renderer supports paragraphs, headings, unordered lists,
fenced code, inline emphasis/code and simple links. Pipe-delimited Markdown
tables are displayed as text; use lists for comparisons in website articles.
Keep each list item on one source line: wrapped list continuations are not yet
joined into the same item by this renderer.

When prose names an implemented API, component, keyword or CLI command, link the
inline code to its canonical Reference page. Use an ordinary relative Markdown
link so the repository remains self-contained, for example
[`signal`](../reference/signal.md), [`Loading`](../reference/loading.md), or
[`gandr build`](../reference/compiler.md#build-and-check). Do not link names inside
code fences, invent links for planned APIs, or rely on a website-only URL. The
small audited registry in [API links](api-links.md) records the
canonical targets used by the site checker.

## Explain behavior before build mechanics

Write application guides around what readers can do: the inputs a function
accepts, the state an interaction changes, the result it produces and when to
use it. Introduce examples by explaining their behavior rather than announcing
that they are complete, source-backed or compiled during the website build.
Keep website extraction and publication details in contributor documentation.
Retain useful source links, upstream credit and implementation limits.

## An example authored in Markdown

Put a complete synchronous GSX component in a normal code fence, with an HTML
comment declaring its verification mode and preview:

````markdown
<!-- gandr:example {"id":"my-counter","mode":"compile","preview":true} -->
```gsx
fn App() {
    signal count = 0;
    return <button onClick={() => count++}>{count}</button>;
}
```
<!-- /gandr:example -->
````

The Goose documentation tool extracts those bytes, checks native and Wasm builds,
and generates the viewer and preview route. See the actual
[first component](../learn/first-component.md). This first inline-preview profile
uses a complete default synchronous component without hidden prefix/suffix setup.
Examples needing async functions, capabilities or a multi-file project use their
existing registered build profile instead.

## Native output

Label printed results consistently with **Output** immediately above their
output block. Use a bold paragraph label for repeated output blocks rather than
repeating section headings, so articles keep unique heading anchors.

A run example can assert terminal output with the following `output` fence:

<!-- gandr:example {"id":"documentation-native-output","mode":"run"} -->
```goose
import std;

fn main() {
    print("Hello from the documentation");
}
```

```output
Hello from the documentation
```
<!-- /gandr:example -->

The website shows verified terminal output; it does not invent a browser preview
for a native command. A fragment can use explicit compile/reject/skip metadata
and context through the documentation checker. A skipped example requires a
reason and is not reported as a successful compilation.

## Source-linked project examples

Existing reusable examples and complete applications keep their actual project
files. A region with `{"ref":"ExampleCounterPlayer"}` identifies the registered
viewer; its normal Markdown fences contain that viewer's complete code. The
build compares the fence bytes with the registered source before rendering.
Multi-file regions include a labeled fence for each file.

Update these derived code regions after editing their source:

```sh
make docs-sync
```

This refreshes the registered source displays, synchronizes their fenced regions,
and rebuilds the local site. Ordinary site builds check these regions without
writing them. The lower-level `gsdoc sync ... --check` command rejects stale
regions without writing. Keep explanatory prose in
Markdown and maintain one authored source for reusable code. Do not hand-edit
both a project file and its source-linked fence. Full sample projects remain
under `examples/apps`; documentation links to their real source tree.


## Develop the documentation website

See [Building Gandr and the website](development.md) for checkout prerequisites,
local serving, watch builds, SDK packaging and regression tests.
