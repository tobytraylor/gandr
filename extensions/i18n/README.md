# Gandr internationalization — starter

An independent Goose-written prototype inspired by [Paraglide's typed message
functions](https://paraglidejs.com/en/basics). No Paraglide, React or JavaScript
translation runtime is a dependency. This is a generated-message library,
with a bounded GSX integration, not a complete localization framework.

## Build and check

From the repository root, with the existing pinned toolchain installed:

```sh
python3 extensions/i18n/build.py
python3 extensions/i18n/check.py
```

The first command generates `build/packages/i18n/messages.goose`, compiles and
runs the actual [example](examples/Messages.goose). The check additionally
compiles/runs that exact source as Wasm, checks representative compiler errors,
and verifies catalog generation with a different locale and message.
`--generate-only` emits the module without compiling the example; `--wasm`
also builds the browser-Wasm example. Python orchestrates processes and hashes;
[src/generate.goose](src/generate.goose) owns parsing, validation and emission.
The generator executable itself is incrementally cached through the existing
compiler bootstrap. General package/import/build graph integration remains open.

## Authoring

[catalog.json](catalog.json) declares supported locales, a base locale, message
identities and their typed arguments. Templates live once in
[messages/en.json](messages/en.json) and [messages/es.json](messages/es.json).
The explorer's app.json is only its source-file listing, not a package manifest.

The GSX integration example is [examples/i18n_gsx](../../examples/i18n_gsx):
it imports this generated module through the ordinary Goose package boundary and
uses the typed locale, parameterized `welcome` message and integer-plural
`inbox` message. Run `python3 scripts/build-i18n-gsx.py` for actual native/Wasm
state transitions and client resumption. The website at `/docs/examples/i18n-messages`
uses that same canonical GSX source for Code and live Preview.

Generated calls are ordinary Goose functions, for example
`messages::welcome(messages::Locale.es, "Ada")`. Locale is an explicit typed
argument; there is no mutable global locale or automatic request/context lookup.
`messages::base_locale()` returns the declared base locale. Arguments are
positional in declaration order and use ordinary Goose checking. String inputs
are byte slices, integer inputs are i64 and boolean inputs are bool. Returned
text is an ordinary growable Goose byte array owned by the caller.

Templates support literal text, `{input_name}` substitution, and a bounded
ICU MessageFormat subset for `select` and integer `plural`, for example:

```text
{role, select, admin {Administrator} other {Guest}}
{count, plural, =0 {No messages} one {# message} other {# messages}}
```

`select` arguments are declared as `string`; plural arguments are declared as
`i64`. The generator emits ordinary Goose branches and `#` is the raw integer
argument (there is no locale number formatting in this slice). The integer
cardinal rules follow CLDR: `one` is absolute integer 1 for English and
Spanish; Spanish also supports `many` for nonzero integer multiples of
1,000,000. Exact `=integer` cases take precedence. See the primary
[Unicode CLDR plural rules](https://www.unicode.org/cldr/charts/50/supplemental/language_plural_rules.html)
and [CLDR number rules](https://www.unicode.org/reports/tr35/tr35-numbers.html).

Nested choices, fractions, ordinals, other locales, number/currency/date/time/
list formatting, and full ICU MessageFormat are deliberately rejected or
deferred. ICU apostrophe quoting/escaping is not implemented; apostrophes are
treated as literal text. Translations can reorder/repeat inputs. All configured locales must provide
exactly the declared messages and input names; omitted/unknown inputs, missing
translations and duplicate JSON keys fail generation. Invalid catalogs do not
replace the previous generated module. Integers and booleans use ordinary
Goose formatting, not locale-specific number or display-name formatting.
Messages produce text, never trusted HTML; rendering must use normal text escaping.

Current generator bounds: 128 flat lowercase message identifiers, eight locale
codes, four arguments per message and 4096 bytes per catalog template. Locale
codes normalize to enum identifiers (for example en-US to en_us); this is not a
complete BCP47 negotiation/canonicalization implementation. The JSON declaration
format and explicit-locale API are a starter contract, not Paraglide file-format
compatibility or the final implicit GSX locale API.

## Remaining work

- B164: language-correct plurals/selects, established message syntax and
  number/currency/date/time/list formatting with an agreed locale-data backend.
- B165: request-owned locale, localized routing, lang/dir and metadata. Explicit
  reactive locale/count updates and matching native/Wasm state now have a bounded
  working GSX example; automatic locale context remains unsupported.
- B166: translator workflow, extraction decision, fallback policy, rich component
  slots, page/locale delivery, incremental project integration and diagnostics.
- B150: broader hardening after the functional path has been reviewed.

The package check and website documentation build execute the same authored
source. The site displays that source and asserted stdout; it does not supply a
live locale-picker preview or claim automatic reactive language switching.

With the local preview running, `node extensions/i18n/tests/site.mjs` checks exact
source/catalog tabs, verified output, documentation and roadmap discovery in
Chromium and Firefox. The broader test suite and exhaustive locale/conformance
checks are separate from this starter.
