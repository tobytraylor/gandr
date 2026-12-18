---
title: "Internationalization / Extensions / Gandr"
description: "Typed Goose message functions generated from translation catalogs."
eyebrow: "EXTENSIONS / INTERNATIONALIZATION"
---

# Internationalization

Optional extension · use this package, another library, or your own implementation.

Translation catalogs become ordinary, typed Goose functions.

## Working starter

**Experimental package · extensions/i18n/**

Declare message names, argument types and supported locales once. A Goose-written generator checks the locale catalogs and emits functions with typed locale and argument parameters.

The same English/Spanish example runs natively and as Wasm. Unknown messages/locales, missing arguments and wrong types fail compilation. Missing translations and unsupported placeholders fail generation.

[Try reactive locale and plural updates in GSX →](../../../examples/i18n_gsx/Component.gsx)

[Read the actual example, catalogs and verified output →](../../../extensions/i18n/examples/Messages.goose)

## Explicit locale, ordinary functions

The starter supports literal text and named input interpolation with string, integer and boolean parameters. Locale is passed explicitly; there is no process-global language setting or automatic GSX context.

Generated applications contain functions and translations, without a catalog parser or JavaScript translation runtime. This prototype does not provide page-specific message pruning or locale loading.

## Typed plural and select messages

A bounded ICU-style catalog syntax now generates ordinary Goose branches for string selects, exact integer cases and English/Spanish integer plurals. The same source executes natively and as Wasm.

[Read the actual catalogs, calls and verified output →](../../../extensions/i18n/examples/Variants.goose)

## What remains

Additional plural locales, fractional/ordinal rules, nested message choices, locale-aware number/date formatting, reactive language switching, request context, localized routing and lang/dir metadata remain open. Catalog workflows, fallback rules and rich component slots need further design.

[Message rules and formatting →](../../design/release-plan.md) · [Framework locale integration →](../../design/release-plan.md) · [Catalog workflow and delivery →](../../design/release-plan.md)

## Influence

[Paraglide's generated message functions](https://paraglidejs.com/en/basics) guide the API. This is an independent Goose implementation; Paraglide, React and its JavaScript runtime are not dependencies.

[Read the package guide →](guide.md)
