---
title: "Router configuration / Gandr"
description: "Choose executable Goose configuration and filesystem routing; understand the planned code-defined route tree."
eyebrow: "ROUTING"
---

# Router configuration

Gandr configures the application through executable Goose. Today the
filesystem-site profile discovers the route tree from files. A public
code-defined route tree is planned, so distinguish build configuration from
manual route declarations before choosing an application structure.

## Configure routing in code

Edit `build.goose` at the application root. It runs during the build and writes
the validated selection consumed by the CLI. Ordinary Goose can choose inputs
and assemble repeated prerender selections. See
[application configuration](../building/configuration.md) for a complete,
source-backed executable example and every supported field.

The filesystem selection names `profile=filesystem-site`, `routes=routes` and
`shared=components.gsx`. The `routes` value selects a directory; it does not
register a URL or component. A `prerender` value selects an already-discovered
URL; it does not create a route. The optional `host` value names native host
source, rather than a browser router or hostname.

Keep authored configuration in `build.goose`; generated selections belong in
`build/`. Do not maintain a second hand-written route table beside discovery.

## Configure the filesystem convention

Create a [filesystem-site project](setup.md), choose its route directory, and
add pages there. For example, `routes/products.gsx` serves `/products`, while
`routes/products/(products).gsx` is that branch's landing page when the sibling
file is its layout. See [route definitions](route-definitions.md) for complete
file trees, named indexes, pathless groups and collision rules.

Matching sibling files provide [layouts](../building/layouts.md). Static
Markdown and interactive GSX pages share discovery; their rendering and client
asset requirements remain independent choices.

## Define the route tree directly in code

Solid's [route definitions](https://docs.solidjs.com/routing/solid-router/route-definitions/)
can be authored as objects or derived from its filesystem manifest. Gandr's
corresponding ordinary-Goose route-definition API is B351 work, not an
implemented alternative to discovery. There is no supported Gandr
`createRouter` call, route-array constructor or manual component-to-path
registration example to copy today.

The intended integration uses the canonical route model for both entry paths,
including matching, layouts, generated destinations and static output. Its
exact public spelling and dynamic-route rules are not settled. The
[route reference](../../reference/routing.md) documents today's contract;
[the roadmap](https://github.com/tobytraylor/gandr/blob/main/docs/roadmap/B351.md) records the code-defined route work.

## Router adapters and hosts

Solid documents different history adapters and server integration. Gandr
currently supplies native request routing and static output through its
supported hosts, plus retained navigation specific to the documentation site.
It does not expose a general browser/hash/memory history adapter selection.

Use [rendering modes](../building/rendering.md) to choose request-rendered or
prerendered pages. Page-specific Wasm is not a public lazy route-subtree API.
A custom native host does not automatically add browser navigation, route
loaders, authentication guards or URL-bound signals.

Solid also describes TanStack and custom-router integrations. Gandr has no
supported JavaScript-router adapter registration; those integrations do not
transfer directly to its Goose-native/Wasm application model. The current
[router roadmap](https://github.com/tobytraylor/gandr/blob/main/docs/roadmap/B017.md) records the corresponding
requirements without selecting another router engine.

Continue with [filesystem routes](route-definitions.md), then
[navigation and location](navigation.md) and
[query synchronization](../building/url-query.md#synchronize-application-state-and-the-url).
