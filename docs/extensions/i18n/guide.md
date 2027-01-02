---
title: "Internationalization / Extensions / Gandr"
description: "Generate typed Goose message functions from locale catalogs."
eyebrow: "OPTIONAL EXTENSION"
---

# Internationalization

One message contract, checked translations and ordinary Goose calls.

This guide documents an optional first-party package, not a required part of
the core platform. You can use another library or your own implementation.

## Start with generated functions

The experimental package lives in `extensions/i18n`. Its Goose-written generator
reads `catalog.json` and `messages/en.json` / `messages/es.json`, then emits
`build/packages/i18n/messages.goose`. The declaration file specifies message
identities and input types once. Every configured locale supplies matching
messages and placeholders.

Run `python3 extensions/i18n/build.py` from this checkout to generate and execute
the example. Run `python3 extensions/i18n/check.py` for native/Wasm output and
representative compiler/catalog checks. This is a workspace package proof;
general application dependency configuration is outside this profile.

The [message example](../../../extensions/i18n/examples/Messages.goose) calls generated functions with an
explicit locale. Compare the English and Spanish catalogs with the typed calls
and their printed results.

The [GSX integration demo](../../../examples/i18n_gsx/Component.gsx) keeps the same generated module at the
component boundary: `App` owns a typed locale and count signal, while
`MessagePanel` receives readonly props and calls the generated functions. The
locale buttons and count controls make both locale switching and plural changes
visible. The [Code and Preview example](../../../examples/i18n_gsx/Component.gsx) uses the
same component source compiled for native SSR and browser Wasm.

<!-- gandr:example {"ref":"ExampleI18nGsxPlayer"} -->

**`examples/i18n_gsx/Component.gsx`**

```gsx
// Source-backed GSX integration example.
// The generated messages module is imported through the ordinary Goose package
// boundary; no i18n-specific compiler syntax is required.
import messages from "../../build/packages/i18n";

fn MessagePanel(locale: messages::Locale, name: string, count: i64) {
    return (
        <section>
            <p>{messages::welcome(locale, name)}</p>
            <p>{messages::inbox(locale, count)}</p>
        </section>
    );
}

fn App() {
    signal locale = messages::Locale.en;
    signal count = 2;
    return (
        <main>
            <button
                onClick={() => locale = messages::Locale.en}
            >English</button>
            <button
                onClick={() => locale = messages::Locale.es}
            >Español</button>
            <button onClick={() => count--}>Fewer messages</button>
            <button onClick={() => count++}>More messages</button>
            <MessagePanel locale={locale} name="Ada" count={count} />
        </main>
    );
}
```
<!-- /gandr:example -->

## Typed calls and locale

A call such as `messages::welcome(messages::Locale.es, "Ada")` passes an explicit
typed locale and text argument. Unknown messages/locales, wrong argument types
and missing arguments fail compilation. `messages::base_locale()` returns the
declared base locale. Locale is explicit throughout this starter; it is not a
mutable global or automatic component context.

Messages currently interpolate `{input_name}` placeholders. Translators can
reorder or repeat arguments. Supported inputs are string byte slices, i64 and
bool. Functions return ordinary growable Goose byte arrays. The result is text,
not trusted HTML. Normal rendering must preserve text escaping.

## React to a locale change

A declared locale enum can also trigger a synchronous [effect](/reference/effect)
when a change needs to do work after the page updates. This example logs the
selected locale. **Update** changes the signal to Spanish. **Keep** assigns the
current value, so the effect does not run again.

<!-- gandr:example {"ref":"ExampleEnumEffectsPlayer"} -->

**`examples/server_enums/EnumEffect.gsx`**

```gsx
import messages from "messages";

fn App() {
    signal locale = messages::Locale.en;
    effect(locale) { value => print("effect locale=", value); }
    return <main>
        <p>{locale}</p>
        <button onClick={() => locale = messages::Locale.es}>Update</button>
        <button onClick={() => locale = locale}>Keep</button>
    </main>;
}
```

**`examples/server_enums/messages.goose`**

```goose
namespace messages;

enum Locale { en, fr, es }
```
<!-- /gandr:example -->

## Scope and next steps

Every configured locale must provide the complete message contract. Missing
translations, undeclared placeholders and omitted inputs fail generation;
there is no silent base-language fallback. A bounded ICU-style plural/select slice is available; numeric interpolation
remains ordinary Goose formatting rather than locale-aware formatting.

Language-correct plurals and formatting are [message rules and formatting](/roadmap). Request-owned
locale and localized routing are
[framework locale integration](/roadmap). Translator workflows, rich component slots, fallback
policy and page/locale delivery are [catalog workflow and delivery](/roadmap).

The API takes guidance from [Paraglide's typed message functions](https://paraglidejs.com/en/basics).
This package is an independent Goose implementation with no Paraglide or React
runtime dependency. It is not complete Paraglide compatibility.


## Typed plural and select messages

Catalogs can express string `select` choices and integer `plural` choices. The
generator checks the argument type and emits ordinary Goose branches; the
application calls typed functions rather than parsing templates at runtime.
Exact integer cases take precedence over categories. English and Spanish integer
rules are supported; Spanish also has `many` for nonzero million multiples.
`#` inserts the raw integer without locale number formatting.

<!-- gandr:example {"ref":"DocI18nVariants"} -->
```goose
import std;
import messages from "../../../build/packages/i18n";

fn main() {
    let english = messages::Locale.en;
    let spanish = messages::Locale.es;

    print(messages::inbox(english, 0));
    print(messages::inbox(english, 1));
    print(messages::inbox(english, -1));
    print(messages::inbox(english, 2));
    print(messages::inbox(spanish, 1000000));
    print(messages::member_status(english, "admin"));
    print(messages::member_status(spanish, "member"));
}
```
<!-- /gandr:example -->

**Output**
<!-- gandr:example {"ref":"DocI18nVariantsOutput"} -->
```text
No messages
Exactly one message
-1 message
2 messages
1000000 mensajes (millón)
Administrator
Miembro
```
<!-- /gandr:example -->

[Open the actual source and translation catalogs](../../../extensions/i18n/examples/Variants.goose). The
same program executes natively and as Wasm; the website verifies its terminal
output. Locale selection is still an explicit typed argument. Nested choices,
fractional/ordinal plurals, broader locale data and general number/date/currency
formatting remain [message rules and formatting](/roadmap). This is a documented ICU-style subset,
not a complete ICU runtime or automatic reactive language switching.
