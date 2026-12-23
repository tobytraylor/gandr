---
title: "Navigation / Gandr"
description: "Link between routes and distinguish ordinary navigation from the documentation host's retained navigation."
eyebrow: "ROUTING"
---

# Navigation

Use ordinary anchors to link to application routes:

```gsx
<nav>
    <a href="/">Home</a>
    <a href="/about">About</a>
</nav>
```

These links work with native-rendered routes and static exports. The browser
loads the destination document and its matching client assets. A link does not
need a special component to remain usable without JavaScript.

## Pathnames and query values

The pathname selects the route. `/about?tab=details` and `/about` select the same
page. Use the [typed query codec](../building/url-query.md) to read integers,
booleans and text, distinguish missing or invalid input, and update owned query
keys while preserving unrelated pairs.

That codec does not automatically bind signals to browser history. Reading
the active location reactively, updating URL-bound signals, replacing a history
entry and intercepting navigation are not yet a general application API.

## Relative links, fragments and external destinations

A destination beginning with `/` is resolved from the origin root. Relative
anchors use normal browser URL resolution; they are not relative to a Gandr
layout component. A query-only destination keeps the current pathname, while a
fragment-only destination identifies an element in the current document.
Fragments stay in the browser and are not sent in HTTP requests. Do not build
paths or query strings by concatenating unescaped user text.

External anchors, downloads and links opened in another tab should retain
ordinary browser behavior. Gandr has no public route-base-aware destination
builder, typed path helper or universal link-interception component today.
Build-time typed destination validation is separate B348 work.

## Imperative navigation and location state

Use an anchor for an ordinary destination. There is no general application
counterpart yet for imperative navigation, relative route resolution, history
replacement, navigation state or hash/memory history selection. A signal
containing a pathname is local state, not the active browser location.

For query-driven filters and pagination, read
[URL synchronization](../building/url-query.md#synchronize-application-state-and-the-url).
That guide distinguishes typed query updates from address-bar changes and
explains missing/invalid/duplicate values and Back/Forward reconciliation.

## Active links, pending transitions and leaving a page

Applications can author ordinary accessible link markup, including an explicit
`aria-current` value when their host knows the current destination. The router
does not supply general reactive active/pending link attributes or a public
navigation-in-progress primitive. Those should not be inferred from CSS classes
used by the documentation shell.

A public leave guard or navigation blocker is also pending. Unsaved form edits,
confirmation during a route change, browser Back and tab-close behavior require
an explicit ownership/cancellation contract. A server authorization check must
still protect sensitive work; link visibility or a client guard is not access
control. See [route data](data.md#protected-routes-and-request-boundaries).

## This documentation site's navigation

The documentation host retains its left sidebar while loading compatible
Learn and Reference articles. It updates the active entry, article outline and
Back/Forward history. This behavior belongs to the documentation application;
ordinary filesystem-site applications should use anchors rather than assume
they inherit that host implementation.

Hovering or focusing an internal documentation link for 75 milliseconds warms
its known page Wasm. Moving away sooner cancels the pending intent. Warming
fetches code bytes, not destination HTML or application data, and does not start
components. The host bounds speculative requests and retained bytes. Ordinary
navigation remains available if prefetch fails.

Read [route data](data.md) for how asynchronous page work differs from
navigation-time preloading.

## Relating this to Solid Router

Solid's [navigation and typed paths guide](https://docs.solidjs.com/routing/solid-router/navigation/)
also covers location, matching, search schemas, pending links, blockers and
preload policies. The sections above give Gandr's current equivalents or their
implementation boundary. Do not import older Solid router components such as
`A` or `Navigate` into Gandr documentation as proposed replacements for anchors.
