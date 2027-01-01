---
title: "Routing / Gandr"
description: "Set up filesystem routes, nested layouts, navigation, typed URL input and route data."
eyebrow: "BUILDING APPS / ROUTING"
---

# Routing

Gandr discovers pages from your route directory. Filenames become URLs,
matching file and directory pairs supply layouts, and `build.goose` selects
the application inputs and pages to prerender.

## Start here

1. [Create and run a filesystem-site project](routing/setup.md).
2. [Name pages and group routes](routing/route-definitions.md). For example,
   `routes/blog/(blog).gsx` serves `/blog`, while `routes/blog/archive.gsx`
   serves `/blog/archive`. A sibling `routes/blog.gsx` supplies their layout.
3. [Link between pages](routing/navigation.md) and
   [decode URL query values](building/url-query.md).
4. [Load data and submit mutations](routing/data.md) and
   [choose how to render each page](building/rendering.md).

## Current scope

**Works today.** Static filesystem paths, index pages, pathless groups, nested
layouts, executable build selection, ordinary links and typed query decoding.
Qualified async profiles support page data reads and writes.

**Planned.** Dynamic path parameters, code-defined routes, checked link
destinations, browser-history bindings and router-integrated data loading.

See the [route reference](../reference/routing.md),
[application configuration](routing/configuration.md) and [roadmap](/roadmap).
The filesystem convention takes inspiration from
[Solid Router](https://docs.solidjs.com/routing/solid-router).
