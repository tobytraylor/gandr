# Solid2 teaching examples and Gandr coverage

Gandr adapts selected examples from Solid's own documentation. This ledger
records the source, changes and tested behavior. These are Gandr adaptations;
they are not endorsed implementations or evidence of full Solid compatibility.

## Adaptations of official documentation examples

| Gandr source | Upstream reference | Adaptation |
| --- | --- | --- |
| [ShippingEstimate.gsx](../../examples/reactivity/examples/ShippingEstimate.gsx) | [Reactivity: shipping estimate](https://docs.solidjs.com/concepts/reactivity/#try-it-a-shipping-estimate) | Scalar quantity, derived subtotal/shipping/total and conditional status text. |
| [DerivedCart.gsx](../../examples/reactivity/examples/DerivedCart.gsx) | [Avoid unnecessary effects](https://docs.solidjs.com/guides/avoid-unnecessary-effects/) | Derives scalar totals rather than relaying values through an effect; adds a boolean discount toggle with integer arithmetic. |
| [ReactiveProps.gsx](../../examples/reactivity/examples/ReactiveProps.gsx) | [Components and JSX: props](https://docs.solidjs.com/concepts/components-and-jsx/#props) | Live quantity through nested components and expression props; product objects are reduced to scalar inputs. |
| [ConditionalClasses.gsx](../../examples/reactivity/ConditionalClasses.gsx) | [JSX `class` properties](https://docs.solidjs.com/reference/solid-web/jsx-properties/class/) | Static class-object conditions update resolved tokens in native SSR and resumed Wasm; stylesheet token validation is outside this adaptation. |

Each is registered in `website/examples/catalog.goose` and has a current Learn
example page. `tests/solid_example_catalog.py` compiles these exact authored
files afresh, builds their native renderers and browser Wasm, and records source,
native, Wasm and initial-image hashes. The strengthened scalar cases validate
independent numeric and text expectations at every event: nine shipping events
cross the threshold both ways and clamp at one, three cart events toggle the
discount on/off around a quantity change, and two updates exercise both nested
line items. Every checkpoint validates the native model and records its state
and HTML hashes.

The JavaScript runner resumes the actual native initial image into persistent
text nodes seeded from native HTML, uses manifest-derived binding IDs, and checks
all 14 event checkpoints against the native rendering. Activation writes nothing;
the clamp produces no redundant publication, and late events after disposal
produce no callbacks. Conditional classes retain their separate native HTML and
actual Wasm token-update proof. This runner uses a minimal DOM host, not a
browser engine.

That check compares Gandr native and Wasm behavior. It does **not** execute the
upstream JavaScript or certify cross-framework semantic equivalence. The existing
`tests/solid_examples.mjs` additionally supplies actual Chromium/Firefox
publication, retained DOM and shipping-threshold behavior when deliberately run
against a matching native host.

## Existing capability examples

Reuse the existing source examples before adding a second copy of a concept.

| Area | Current examples | Current boundary |
| --- | --- | --- |
| Signals and derivations | Counter, ShippingEstimate, DerivedCart | Language signals and tracked derivations; no general dynamic reactive graph. |
| Conditional dependencies | ConditionalMemo, WrappedConditionalMemo | Pure unary/eager scalar wrappers retain active masks; opaque calls and logical expressions stay conservative. |
| Component branches | ConditionalChildren, NestedChildren | Supported async-view Show lifetimes and cancellation; distinct from conditional text. |
| Semantic classes | ConditionalClasses | Bounded class objects/arrays; no arbitrary dynamic keys or CSS type contracts. |
| Effects and cleanup | EffectCleanup, RecordEffect, NestedRecordEffect | Supported trigger shapes and explicit scalar cleanup; general helper-created reactive lifetimes remain unfinished. |
| Children and context | NamedChildren, AncestorContext | Typed markup slots, empty defaults, forwarding and bounded nominal readonly ancestor values; not general stored render factories/interfaces. |
| Keyed lists and drafts | KeyedUsers, NamedUsers, NestedCollectionDraft, CollectionClearDraft | Bounded records, retained rows and transactional edits; not nested/runtime-sized resumable collections or general property subscriptions. |
| Forms | Preferences, TextInputs, [NumberInput](../../examples/forms/NumberInput.gsx), checkbox/select examples | Controlled bounded string values and native browser constraints; numeric coercion and general form/navigation contracts remain separate. |
| Selected records | [SelectedRecordProjection](../../examples/records/SelectedRecordProjection.gsx) | Read-only index selection with conservative list/index dependencies; no mutable or stable-key lens. |
| Action preparation | [Pending proposal](../../examples/actions/Optimistic.gsx) | Queued scalar preparation and one busy task lane; no concurrent optimistic transaction or automatic revalidation. |
| Async and boundaries | Existing async, Loading, Errored, Reveal and streaming examples | Each profile has explicit limits; a working bounded combination does not imply unrestricted composition. |

`KeyedUsers.gsx` and the other project examples are not additional translations
of official Solid example programs. Keep upstream attribution precise rather
than promoting every Solid-inspired feature to a conformance claim.

## Remaining B015 work

B015 remains partial. Expand the conformance catalog alongside B002/B004–B014
and the compatibility ledger. General mutable stores and projection lenses, arbitrary dynamic
ownership, render factories/refs, unrestricted async composition, concurrent
optimistic transactions and application-router integration still need implementation before
corresponding translated examples can claim equivalent behavior.

A new adaptation needs the exact upstream reference, an explicit change note,
canonical source registration, appropriate fresh native/Wasm/browser behavior,
Learn/Reference coverage and truthful publication associations. Future fuller
conformance should execute the upstream examples too; the current native/Wasm
check deliberately reports `upstreamJavaScriptExecuted: false`.

## December23 reuse review

Both [Awesome Goose](https://github.com/carabistouflette/awesome-goose) and
[Goose Index](https://github.com/safdafang/goose-index) were checked for this
coverage increment. URL, HTTP and task-planning libraries do not supply the
compiler-generated state, native HTML and resumed Wasm publication contract
being tested. No suitable UI conformance adapter was identified. Reuse the
existing authored examples, catalog compiler runner, standard HTML parser and
shared browser bridge; no new dependency or second example implementation is
needed. Catalog listings alone are not compatibility or license evidence for
adopting their projects. This review does not authorize a router or runtime
migration.
