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

When prose names an implemented API, component, keyword or CLI command, link the
inline code to its canonical Reference page. Use an ordinary relative Markdown
link so the repository remains self-contained, for example
[`signal`](../reference/signal.md), [`Loading`](../reference/loading.md), or
[`gandr build`](../reference/compiler.md#build-and-check). Do not link names inside
code fences, invent links for planned APIs, or rely on a website-only URL. The
small audited registry in [API links](api-links.md) records the
canonical targets used by the site checker.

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

The website producer exports content, layouts and example source into
`build/website-source`. The ordinary [`gandr dev`](../reference/compiler.md#build-and-check)
watcher compiles that project and serves successful updates. Installed application
builds do not require the website's Python producer.

```sh
make dev
# After prerequisites have already been prepared:
make dev ARGS="--prepared"
```

A prose edit generates changed source bytes, then the native watcher rebuilds
affected pages and reloads the browser. CSS replacement retains live values;
ordinary page replacement currently restarts the host and resets browser state.
Documentation fences are extracted into source previews during development.
Use the strict website build to rerun compilation/output proofs before publishing;
a development refresh does not create a verification receipt.

If executable demo or extension source changes, the producer reports that its
prepared inputs need refreshing. Run `python3 website/build.py --prepare-only`
and restart the development session. The repository design note `docs/design/website-watch.md` records the
contributor/consumer boundary and generated output locations.
