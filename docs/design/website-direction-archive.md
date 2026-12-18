# Preserved website direction material

Historical wording collected while making the public docs describe current behavior.
This is planning/history, not the current API contract. Roadmap requirements remain
the canonical public plan; do not restore these passages without checking the code.

## docs/learn/glossary.md

---
title: "Glossary / Gandr"
description: "The terms used by Gandr's current signals, async profiles and native/Wasm rendering."
heading: "Gandr glossary"
eyebrow: "GETTING STARTED"
lead: "A small vocabulary for the language, its runtime and the parts that remain planned."
---

An owner governs the lifetime of reactive state, subscriptions and work. The
current async-view profile assigns lifetimes to static component instances.
Disjoint changes can publish independently while a shared change remains coherent.
[Static async ownership](/docs/concepts/ownership) is implemented; a [Show branch](/docs/reference/show) supplies conditional mounting; nested
branches and general cleanup remain planned.

A visible set of values that belongs to a completed publication. During an
async refresh, the current bounded owner keeps its previous view until the new
sources, async results and dependent values can publish together. This avoids
showing a mixture of incompatible old and new results. General boundary-scoped
publication remains planned. See [async signals](/examples/async-signals).

A planned place to control subtree readiness, error handling or reveal timing.
Loading, Errored and Reveal are the Solid 2.0 reference direction; they are not
implemented Gandr APIs yet. The existing whole-owner async view is narrower.
Follow [async boundaries](/roadmap) for that work rather than assuming a familiar tag
from another framework is accepted by the compiler.


## docs/learn/routing.md

Shared definitions are supplied through the configured `components.gsx`. General application imports are separate planned work; a folder named `lib/` does not automatically import its contents.

The current layout profile supports static Markdown descendants. Applying these layouts to ordinary GSX pages is rejected until general children/layout composition is implemented. Root-shell declarations, async layouts and automatic folder content catalogs remain planned. This is why the website's GSX teaching pages compose their shared Docs shell explicitly.

Declare `Title` and `Meta` in GSX; a static Markdown layout can feed them validated frontmatter. Later declarations override matching defaults. Reactive title updates and disposal restoration remain planned.

Typed active-route bindings and URL-backed signals are planned. The accepted direction is one router-owned reactive authority: reading uses validated typed route/search state; writing navigates or updates the URL; Back/Forward updates the same state. Defaults, invalid values, repeated query parameters and push-versus-replace history policy need an explicit contract. Syntax has not been selected, so there is no working `useRoute`, query-signal or typed navigation API to demonstrate yet. Do not build two independently synchronized signals as a workaround.

## docs/learn/learning-path.md

Next read [flush](/docs/reference/flush), [latest](/docs/reference/latest) and
[effects](/docs/reference/effect). They explain when writes become visible and
why a value read inside an event may still be the committed value. The effect
implementation currently supports printing; general effects and cleanup remain
planned.

Then explore [independent async children](/examples/independent-children) and
[async component ownership](/docs/concepts/ownership). Static instances now own
their work; independent changes can finish separately and shared changes stay
coherent. These examples use ordinary async functions. General
dynamic async children and Loading, Errored and Reveal boundaries remain
[planned work](/roadmap). They are not additional steps you can run yet.

Once you understand the examples, use [Reference](/docs/reference) for exact
supported syntax and profile limits. The [roadmap](/roadmap) records the missing
framework areas so that a planned feature is not mistaken for a working API.


## docs/learn/project-structure.md

Ordinary Goose modules already work. General Gandr application imports, server/browser capability checking and a project-wide lib convention are still planned; static compiler includes are not that complete module system.

## docs/learn/quick-start.md

## Make your first change
Open website/routes/index.gsx for the landing page and website/components.gsx for shared components. Content pages live in website/routes/(content)/docs as Markdown. Rebuild with make build and restart the native server after changing compiled page content or preloaded assets. A watch server and hot reload remain planned.

## docs/extensions/i18n/guide.md

Run `python3 packages/i18n/build.py` from this checkout to generate and execute
the example. Run `python3 packages/i18n/check.py` for native/Wasm output and
representative compiler/catalog checks. This is a workspace package proof;
general application dependency configuration remains future work.

## docs/learn/concepts/loading.md

This bounded profile accepts one component or direct Loading/Reveal/Errored child, a static intrinsic HTML fallback
and up to eight boundaries, including nesting. The async signal belongs in the child;
passing an unresolved async value from outside is not supported yet. Loading
can be returned by a Show child. Show/For inside Loading,
reactive/component Loading fallbacks, `on`/reset and pending indicators
remain pending. A bounded Errored supplies failure UI and composes with Loading/Reveal.
See [Composing async boundaries](/docs/concepts/boundary-composition). Read the [Reference](/docs/reference/loading) for exact rules.

## docs/learn/concepts/nested-reveal.md

This does not change together's minimal-readiness rule. With an inner group
whose first content is available earlier, the outer could release earlier
while the inner tail remains pending. The policy fixtures cover that behavior.

This slice accepts direct Loading or Reveal children. Static component wrappers
around individual slots are not discovered automatically. There are at most
eight total groups, sixteen Loading boundaries and sixteen async signals, with
one to eight direct slots per group. Membership and policy are static.
Errored composition, dynamic registration and streaming SSR remain pending.

## docs/learn/concepts/ownership.md

Refresh this panel retries its result with the current input. Returned refresh
promises, error fallbacks and general recovery boundaries remain planned.

The separate [Loading profile](/docs/reference/loading) now builds on these
owners to show a static first-readiness fallback and retain ready refresh
content. A Show child may return Loading. The static-only profile described
above does not itself add boundary controls; nested readiness, Errored/Reveal
and compiled streaming output remain pending. See the [example](/examples/loading).


## docs/learn/concepts/components.md

## Functions and structure
A component is authored as a function returning GSX structure. Lowercase tags are intrinsic HTML elements; uppercase names refer to component definitions supplied to the compiler. The long-term component model is asynchronous and renderer-neutral. Current profiles implement narrower static and keyed slices.

## docs/learn/concepts/errored.md

Cancellation and disposal are lifecycle events, not application failures.
The boundary renders only safe projected failures; rich RPC errors, fallback-thrown
escalation and general recovery handlers remain future work. The
[nested recovery guide](/docs/concepts/nested-errored) explains nearest handling,
parent retries and independent sibling failures.


## docs/learn/concepts/async.md

Multiple static component instances can contain async signals with separate
static lifetimes. A child can follow a live parent input while an independent sibling
retains its own completed value. Eligible sibling requests overlap, completed
SSR resumes without refetch, and publication remains coherent. The
[static composition example](/examples/static-components) is the actual source.
[Independent child ownership](/docs/concepts/ownership) lets disjoint updates
finish separately while one shared change remains coherent. Dynamic mounting
and general nested UI boundaries remain pending. The first [Loading boundary](/docs/concepts/loading) now provides static first-readiness fallback and retained refresh; the bounded [Errored boundary](/docs/concepts/errored) provides typed local failure recovery.

## Explicit limits
Defined functions accept zero to four integer/boolean arguments and scalar, bounded string or flat-record results. External capability adapters still take and return one integer. Multiple static components have compiler-assigned lifetimes and coherent update groups, with at most four async signals in total. See the [static composition example](/examples/static-components). The separate first [Loading slice](/docs/reference/loading) and bounded [Errored slice](/docs/reference/errored) are implemented. Reveal, returned refresh promises, general async iteration and nested dynamic owners remain pending.


## docs/learn/concepts/reveal.md

Policies are static props. Groups have direct Loading children and may be
mounted as a whole through Show. Direct nested Reveal and nested Loading work.
Single-error Loading/Reveal composition is covered by
[Composing async boundaries](/docs/concepts/boundary-composition). Keyed/dynamic
slot membership and nested error escalation remain pending. Native SSR
resumes completed images without fetching again; pending I/O is not transferred.

## docs/learn/building/server-actions.md

A second dispatch for the same busy result is ignored. A transport failure
clears pending and retains the last confirmed result; the current prototype
exposes a coarse failure through its diagnostic interface. Rich application
error presentation remains future work. No action is automatically retried.

## docs/learn/building/styling.md

## Current exclusions
Less, Sass and SCSS are excluded from first-party integrations. There is no selected Tailwind authoring path or shadcn port. Accessible component primitives and their visual theme remain separate planned layers.


## docs/learn/building/forms.md

This slice supports the default static profile, single selects with direct
static options, string radio values, submit buttons/Enter and boolean `required`.
Multi-select, dynamic options, keyed/async controls, files, native reset/state
adoption and general FormData remain future work. Explicit server writes are
covered separately by the action profile. Broader
validation policies and hardening are deferred while the functional path grows.

## docs/learn/building/server-functions.md

## Try the real path
The [server-function example](/examples/server-functions) uses a controlled HTTP lookup, not a database. [Owned record results](/examples/async-records) extend the same bridge. General authentication/context, production transport policy, database integration and general mutation/revalidation APIs remain planned. The first [explicit form action](/examples/server-actions) demonstrates a bounded process-memory backend write.

## docs/learn/building/checkboxes.md

## Scope and limits
The default profile also supports bounded text inputs, single selects, radio
groups and local submission with native required validation. See
[Forms and submission](/docs/building/forms). Broader validation, form serialization
and server mutations remain pending. Async-view and experimental collection
checkbox handlers are rejected. Typed callback ownership and general browser
bindings have separate contracts.

## docs/learn/building/rendering.md

## Streaming direction
A separate output runtime demonstrates immediate handles, bounded child streams and late patches. GSX lowering into that runtime, native incremental streaming HTTP and general boundary-scoped publication remain pending. SSG and direct host static routing are also planned rather than implemented deployment features.

## docs/reference/routing.md

`docs.gsx` beside `docs/` is a static Markdown layout, not a leaf page. Nested matching layouts compose outer to inner. Each layout places `children` once and declares its required string frontmatter input through `page`. A named index child supplies landing content. Ordinary GSX descendants under these layouts are currently rejected; general GSX/async layout composition remains pending.

The Docs site provides active-link presentation, outline tracking and compatible partial document navigation. These do not expose a public typed router binding. The roadmap records planned router-owned reactive path/search state, validated defaults, history policy and Back/Forward updates. The API syntax is unselected and query-bound signals are not implemented.

## docs/reference/markdown.md

## Limits
Folder-wide content catalogs, rich metadata, general reactive/async children and SSG remain planned. See the [live Markdown example](/examples/markdown) and [testing guide](/docs/building/testing).


## docs/reference/loading.md

Loading is not an error handler. Failed refreshes retain ready content with
existing diagnostics; a first-readiness failure leaves fallback. Existing
explicit refresh/retry works on a visible ready async signal. A separate bounded [Errored boundary](/docs/reference/errored) supplies typed fallback/retry; general domain/local recovery remains pending.

## docs/reference/ownership.md

The separate [Loading profile](/docs/reference/loading) now builds on these
owners to show a static first-readiness fallback and retain ready refresh
content. A Show child may return Loading. The static-only profile described
above does not itself add boundary controls; nested readiness, Errored/Reveal
and compiled streaming output remain pending. See the [example](/examples/loading).


## docs/reference/components.md

## Props
The scalar profile supports integer and boolean props, including read-only live derived values. Child source authority is distinct from a live parent prop. The default synchronous profile supports typed owner callbacks and forwarding through static components; see [callback reference](/docs/reference/callbacks). Async/dynamic callbacks, typed inherited requirements and dynamic component ownership remain planned.

## docs/reference/(reference).md

For a first pass through the system, follow the [learning path](/docs/learning-path). Use the [glossary](/docs/glossary) to distinguish storage lifetimes, reactive owners, tasks and the planned boundary model.


## docs/reference/async.md

`refresh(asyncSignal)` is supported in events in the bounded async-view profile.
It stages retry intent with source writes, retries unchanged or zero-argument
inputs, cancels obsolete transitive work and retains unrelated completed values.
The last coherent DOM remains visible until publication. This is a void action;
returned settled promises, `await refresh(...)` and `affects(...)` remain pending.
The first [Loading boundary](/docs/reference/loading) handles bounded first readiness and retained refresh; broader nested readiness, Errored and Reveal remain pending. See
[refresh and retry](/examples/async-refresh).

## docs/reference/head.md

## Example and limits
The [Markdown routing example](/examples/markdown) shows a real template-backed page. See [head and metadata](/docs/building/metadata); disposal restoration and richer head APIs remain planned.


## docs/reference/effect.md

The first helper/cleanup slice supports synchronous scalar triggers, one helper-local handle and one cleanup registration. Cleanup contains one ordinary helper call receiving that handle. General captures, multiple registrations, asynchronous cleanup, cleanup failure recovery and general dynamic ownership remain pending. Existing print-only effects require no support module. Returned cleanup blocks are not supported; use the explicit registration form.

## docs/reference/reveal.md

Arbitrary descendant discovery, keyed/dynamic
slot registration, nested error escalation, reactive order changes
and streaming remain pending. Unhandled first-readiness failures retain Loading fallback
with diagnostics; source changes or remount may recover. A handled Errored
fallback is ready output under the composition rules below. General nested
error escalation remains pending.
