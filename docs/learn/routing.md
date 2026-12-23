---
title: "Routing / Gandr"
description: "Set up filesystem routes, nested layouts, navigation, typed URL input and route data."
eyebrow: "BUILDING APPS / ROUTING"
---

# Routing

Gandr discovers pages from your project's route directory. Descriptive filenames
become URLs, matching file/folder pairs supply layouts, and executable Goose
configuration selects the application inputs and static pages.

The route conventions take inspiration from
[Solid Router](https://docs.solidjs.com/routing/solid-router) and SolidStart.
This section explains Gandr's implemented behavior, using a similar progression
from setup to route definitions, nesting, navigation and data loading.

## Choose code configuration or filesystem routing

Start with [router configuration](routing/configuration.md). It separates two
choices that are easy to confuse: running Goose code to configure the build,
and declaring an application's route tree directly in code.

| Approach | Gandr today |
| --- | --- |
| Executable build configuration | Supported: `build.goose` selects the route directory, shared inputs, host and static URLs. |
| Filesystem discovery | Supported: files and sibling layouts supply the route tree. |
| Code-defined route tree | Planned under B351; there is no public manual route-definition API yet. |

Solid supports code-defined routes and a filesystem adapter over its route
model. Gandr's documentation follows that distinction without presenting
Solid's JavaScript APIs as Goose APIs.

## Set up an application

Follow [router setup](routing/setup.md) to create a filesystem-site project and
start the ordinary development watcher. Read
[application configuration](building/configuration.md) to select routes, shared
components, static pages, assets and a native host.

## Define pages and nesting

[Route definitions](routing/route-definitions.md) cover descriptive filenames,
`index` and named indexes, pathless directory groups, collision diagnostics,
Markdown pages and metadata. [Nested routes and layouts](building/layouts.md)
show how matching sibling files wrap descendant pages.

For example, `routes/blog/(blog).gsx` serves `/blog`, while
`routes/blog/archive.gsx` serves `/blog/archive`. A sibling `routes/blog.gsx`
provides their layout. A directory `(marketing)/` organizes files without adding
that name to the URL.

## Navigate and read URL input

[Navigation](routing/navigation.md) starts with ordinary anchors and explains the
documentation host's retained navigation and link-intent code warming.
[Typed URL query values](building/url-query.md) cover checked reads and updates,
including invalid and duplicate parameters. Its [URL synchronization section](building/url-query.md#synchronize-application-state-and-the-url) explains which steps the codec handles and which browser/history integration remains planned.

## Load and render data

[Route data](routing/data.md) connects the supported async components, server
calls, mutations and boundaries. [Rendering modes](building/rendering.md)
explain native SSR, static generation, resumption and mixed hosting.

## Current scope

The application router currently matches static filesystem paths. A public
code-defined route tree, dynamic path parameters, general retained client
navigation and integrated route-data caches are not implemented. The
[route-file reference](../reference/routing.md) gives the compact contract;
the [roadmap](../design/release-plan.md) tracks the remaining work.

## Routing topic map

Use this map when coming from Solid's routing section. Supported behavior is
explained in the linked Gandr guide; remaining integration is identified there.

| Topic | Gandr guide and scope |
| --- | --- |
| Setup, build configuration and filesystem adapter | [Configuration](routing/configuration.md) and [setup](routing/setup.md); manual route trees remain B351. |
| Static, nested and index routes; pathless groups | [Filesystem routes](routing/route-definitions.md) and [layouts](building/layouts.md). |
| Dynamic/optional/splat parameters, filters, route metadata | [Matching limits](routing/route-definitions.md#conventions-that-are-not-implemented); no public parameter matcher yet. |
| Links, location, relative URLs, history and scroll | [Navigation](routing/navigation.md); anchors work, public reactive location/navigation bindings remain pending. |
| Search values, typed defaults and URL synchronization | [Query values](building/url-query.md); checked codec, explicit synchronization boundary. |
| Active/pending links, navigation guards and preloading | [Navigation](routing/navigation.md); documentation-host behavior is distinguished from application APIs. |
| Loaders, cached reads, mutations, forms and revalidation | [Route data](routing/data.md); supported async/server profiles, with router integrations called out. |
| Server rendering, resumption and static generation | [Rendering modes](building/rendering.md); matched native/Wasm state and host-specific streaming. |
| Browser/hash/memory history and custom router integration | [Configuration](routing/configuration.md#router-adapters-and-hosts); no interchangeable public history adapters yet. |

The reference is the current [Solid Router section](https://docs.solidjs.com/routing/solid-router/),
including its [Router 2 migration boundary](https://docs.solidjs.com/migration/from-solid-router/).
Gandr does not introduce the removed component-based router API as a compatibility layer.
