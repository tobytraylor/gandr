# Solid 2.0 examples translated into GSX

These are **runnable adaptations**, not a claim of full Solid compatibility. Each compiles to native Goose and its own page-level Wasm module. Application logic and derivations remain Goose; the browser bridge supplies DOM/memory capabilities.

The website's **[example explorer](../../../website/examples/README.md)** at `http://localhost:5575/learn/examples` displays these actual source files with a topic sidebar and Code/Preview views. The [Learn comparison guide](../../../docs/learn/by-example.md#coming-from-solid-or-javascript) places them in the learning sequence. The separate comparison index is retired; each executing preview links back to its Learn walkthrough.

| GSX source | Learn page | Official example and adaptation |
|---|---|---|
| [ShippingEstimate.gsx](ShippingEstimate.gsx) | `/learn/examples/shipping` | [Reactivity: shipping estimate](https://docs.solidjs.com/concepts/reactivity/#try-it-a-shipping-estimate). Quantity, subtotal, shipping threshold and total; shorter conditional status text. |
| [DerivedCart.gsx](DerivedCart.gsx) | `/learn/examples/cart` | [Avoid unnecessary effects](https://docs.solidjs.com/guides/avoid-unnecessary-effects/). Derive totals rather than synchronizing another signal. Simplified scalar cart; boolean discount toggle is an extension, with integer percentage arithmetic. |
| [ReactiveProps.gsx](ReactiveProps.gsx) | `/learn/examples/props` | [Components and JSX: props](https://docs.solidjs.com/concepts/components-and-jsx/#props). Parent quantity stays live through nested components and expression props. Product objects are reduced to integer price/quantity. |
| [ConditionalClasses.gsx](../../reactivity/ConditionalClasses.gsx) | `/learn/examples/conditional-classes` | [JSX `class` properties](https://docs.solidjs.com/reference/solid-web/jsx-properties/class/). Static class-object conditions update resolved tokens in native SSR and resumed Wasm; this adaptation does not validate stylesheet tokens. |

The GSX declarations use `signal`, bare reads and ordinary assignment, as agreed. Tracked initializers infer read-only derived signals, replacing `createMemo` wrappers in these examples. Child props remain read-only reactive bindings; they are not snapshots and cannot be assigned in the child. Component parameter bindings have GSX prop semantics, not ordinary by-value Goose function-argument semantics. Use `signal local = untrack(prop)` for independently writable state seeded once from a prop.

The compiler additions needed for these three official adaptations are boolean signals, inline conditional string expressions with HTML escaping, and live integer props across static component boundaries. The namespace option separates each generated native model and Wasm bundle.

[KeyedUsers.gsx](KeyedUsers.gsx), shown at `/learn/examples/keyed`, is an additional project example for the [bounded keyed-record slice](../../../docs/design/keyed-rendering.md). It exercises integer/boolean object records, live item props, selective updates and retained local state across reorder/removal/reinsertion. It is not a fourth official-example translation. The separate NamedUsers example covers owned UTF-8 fields. Nested collections, callbacks in keyed rows and unrestricted dynamic component mounting remain unsupported.

From a Gandr contributor checkout (these are not installed-SDK application commands):

```bash
python3 scripts/build-reactor.py
make run
```

Open **http://127.0.0.1:5575/learn/by-example** for the guide or **http://127.0.0.1:5575/learn/examples** for the catalog. Build output is under `build/solid_examples/{shipping,cart,props}/`; each directory contains generated Goose, a manifest and a native fixture. Delivery modules are `build/public/solid-{shipping,cart,props}.wasm`.

```bash
npm test -- --examples-only
# Or the complete regression suite:
npm test
```

Tests compare native and Wasm values, verify server HTML without JavaScript, activation without initial writes, shipping-threshold changes, boolean updates, live props across two boundaries, conditional text, disposal and escaped SSR strings. Evidence: [solid-examples-checks.json](../../../results/solid-examples-checks.json).

The translated-example suite contains 15 checks. The full test inventory and current syntax limits are recorded in the [language prototype](../../../docs/design/solid-language-prototype.md). The original measurements were approximately 20–21 KB raw per translated page, excluding shared browser helper files and the state image; consult the JSON reports for current sizes. The demo serves modules uncompressed. These are implementation measurements, not a framework performance comparison.

The governing design and important known differences—including update scheduling—are in [solid-compatibility.md](../../../docs/design/solid-compatibility.md). Solid 2.0 is the functionality/API reference; Leptos informs Wasm-specific choices. These examples intentionally do not disguise unsupported async boundaries or stores as working features.
