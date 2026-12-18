---
title: "Project structure / Gandr"
description: "Find pages, shared components, verified examples and generated outputs."
eyebrow: "GETTING STARTED"
---

# Project structure

Find pages, shared components, verified examples and generated outputs.

## Authoring sources
The website discovers pages under website/routes. A GSX page declares fn Page(). Shared website components are in website/components.gsx and styling is in website/site.css. The native document and asset shell is website/server.goose.

## Content and layouts
Markdown pages use a matching GSX template. Here, website/layouts/documentation.gsx supplies the layout and typed frontmatter contract for its docs folder. A named index such as (reference).md becomes the folder URL. See [routing](routing.md).

## Examples and libraries
Runnable examples have one real authored source. website/examples/catalog.goose connects that file to its public source view and supported preview. Checked documentation snippets live in website/snippets and are registered in docs/examples.json.

Ordinary Goose helper modules work through explicit package imports. The bounded
portable slice resolves scalar, enum and checked UTF-8 text helpers for both
native and browser builds, records their resolved files for dependency-aware
rebuilds, and rejects native-only capabilities. This is not yet a general
GSX project import resolver: arbitrary packages, richer signatures and broader
target visibility remain outside the supported slice.

## Generated files
build and build/public/pages contain build products. Edit the authored GSX, Markdown or Goose input, then rebuild; changing generated output loses the connection between the visible source and executable application.
