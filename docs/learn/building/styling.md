---
title: "Styling and assets / Gandr"
description: "Ordinary CSS is the canonical styling language."
eyebrow: "BUILDING APPS"
---

# Styling and assets

Ordinary CSS is the canonical styling language.

## Static stylesheets
Prefer shared semantic classes and ordinary CSS. Styles can use descendants, direct children, pseudo-classes, inheritance and the cascade. This site uses website/site.css; page structure remains in GSX and Markdown templates.

## Reactive class changes
UI state primarily changes semantic class membership while stylesheet definitions remain static. This keeps component markup concise. It is an authoring choice, not a promise that a particular selector shape always runs faster.

Use inline boolean objects in [`class`](../../reference/class.md) for conditional names, and arrays to combine
them with base classes. The [conditional classes walkthrough](conditional-classes.md)
includes the real source and a running preview.

## Theme tokens
A small token vocabulary means documented CSS custom properties for shared colors, spacing and typography. It is not a utility-class DSL. Component CSS colocation, scope boundaries and continuous dynamic values still require design work.

## Current exclusions
Less, Sass and SCSS are excluded from first-party integrations. There is no selected Tailwind authoring path or shadcn port. The optional [UI package](../../extensions/ui/index.md) supplies a small set of source primitives through compiler includes; it is not a complete installable component suite.
