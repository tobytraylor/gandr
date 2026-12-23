---
title: "Documentation reference links / Gandr"
description: "Canonical API and command links checked during the documentation build."
eyebrow: "CONTRIBUTING"
---

# API and command links

Documentation prose links implemented Gandr APIs to their canonical Reference
sections. The links remain ordinary relative Markdown links so the repository
articles stand alone; the website styles those links as compact reference pills.

Use inline code for lookup terms such as language keywords, GSX element names,
API names and commands. Linked inline-code terms receive the boxed treatment
regardless of the destination; ordinary prose links retain their normal link
appearance. Unlinked inline-code terms also keep their standard code box.

The registry is explicit and covers the implemented public Reference surface.
It is intentionally a registry rather than a blind text linkifier: ordinary
English words are not matched, and a name inside a code fence is not a prose
reference.

- [`signal`](../reference/signal.md)
- [`effect`](../reference/effect.md)
- [`untrack`](../reference/untrack.md)
- [`flush`](../reference/flush.md)
- [`latest`](../reference/latest.md)
- [`update`](../reference/update.md)
- [`Loading`](../reference/loading.md)
- [`Errored`](../reference/errored.md)
- [`Reveal`](../reference/reveal.md)
- [`For`](../reference/for.md)
- [`Show`](../reference/show.md)
- [`from`](../reference/context.md#syntax)
- [`Children`](../reference/children.md)
- [`Title`](../reference/head.md#title)
- [`Meta`](../reference/head.md#meta)
- [`gandr build`](../reference/compiler.md#build-and-check)
- [`gandr check`](../reference/compiler.md#build-and-check)
- [`gandr dev`](../reference/compiler.md#build-and-check)
- [`gandr export`](../reference/compiler.md#build-and-check)
- [`gandr lsp`](../reference/editor.md)
- [`gsxc --lsp`](../reference/compiler.md#compiler-owned-gsx-language-server)
- [`cleanup`](../reference/effect.md#ordinary-helper-calls-and-cleanup)
- [`await`](../reference/async.md#let-and-await)
- [`action`](../reference/actions.md#server-declaration)
- [`actions`](../reference/actions.md)
- [`async`](../reference/async.md)
- [`while`](../reference/async.md#while-loops-and-later-turns)
- [`attributes`](../reference/attributes.md)
- [`bindings`](../reference/bindings.md)
- [`callbacks`](../reference/callbacks.md)
- [`class`](../reference/class.md)
- [`components`](../reference/components.md)
- [`editor`](../reference/editor.md)
- [`forms`](../reference/forms.md)
- [`fragments`](../reference/fragments.md)
- [`markdown`](../reference/markdown.md)
- [`ownership`](../reference/ownership.md)
- [`inspect`](../reference/resources.md#non-consuming-inspection)
- [`request context`](../reference/request-context.md)
- [`routing`](../reference/routing.md)
- [`server functions`](../reference/server-boundaries.md)
- [`text`](../reference/text.md)

This is an authoring aid and link-integrity contract, not an automatic
linkifier. Add a row when a new implemented public API is introduced and add
the corresponding explicit links in prose. Code fences, external references,
and planned/unsupported APIs remain untouched.
