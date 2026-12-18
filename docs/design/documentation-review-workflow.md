# B104: feature, example and article review

Toby selected this workflow December 11, 2026. The aim is to review actual
behavior, the code used to express it and the explanation together.

## The coverage inventory

The initial topic map is [documentation coverage](documentation-coverage.md).
The detailed inputs are the [Learn inventory](solid-learn-inventory.md) and
[Reference inventory](solid-reference-inventory.md), with machine-readable JSON
next to each document. The live upstream navigation is the completeness boundary;
navigation coverage does not certify every article's semantics or every API.

For each entry, retain the official source, current Gandr coverage, existing
backlog IDs, actual docs/examples, missing work and an acceptance target. Review
the upstream article body when selecting its feature packet. Explain a deliberate
Goose adaptation instead of adding a JavaScript helper only to match a name.

`adapted` describes authoring direction, not full type/lifecycle coverage.
`partial` requires explicit implemented scope. A missing route must stay missing
until its content exists. Deferred feasibility questions remain deferred.

## One review packet at a time

Each implementation increment should provide:

1. A concrete user task and the current limitation it removes.
2. A small supported contract, profile limits and any open authoring decisions.
3. One actual source example, compiled by the normal toolchain. Link its live
   preview where applicable; label internal/runtime-only or design-only examples.
4. A Learn article showing how and why to use it, and Reference text for its
   exact syntax, types, lifetime, errors and limits.
5. Focused evidence for the new behavior, rejection cases and affected existing
   behavior. Displayed source must come from the same file that was tested.
6. A short review note identifying the language, behavior and prose choices for
   Toby to assess. Feedback can change the API before broadening the feature.

Do not prepare many equivalent spellings or add temporary compatibility aliases.
Do not publish an unsupported how-to page to fill a navigation slot. A clearly
marked coverage/planning document may describe pending work.

## Test cadence

During development, run narrow compiler checks, the affected native/Wasm example,
and targeted browser/content checks where needed. Ownership changes still need
meaningful focused lifetime/sanitizer checks; an early compiler pass alone is not
evidence of correct disposal or UI behavior.

Toby asks to defer the full project suite and broad integration sweeps until
the increment's behavior, code and documentation have been reviewed/agreed.
Then run the consolidated checks and record the actual results. Keep failed
attempts; distinguish a resumed set of checks from one successful full invocation.
Performance comparison runs remain separately authorized work.

## First reviewable documentation increment

The [learning path](http://127.0.0.1:5575/docs/learning-path) and [glossary](http://127.0.0.1:5575/docs/glossary) connect
the existing supported slices. They add no runtime capability and explicitly
label general boundaries/dynamic ownership as planned. Review targets:

- Can a new reader follow Goose → project → signals → composition → async →
  native/browser rendering without first learning another framework's APIs?
- Do definitions distinguish language storage, reactive owners and output scopes?
- Are profile limits and missing features clear without dominating each article?
- Do links lead to actual code and applicable running examples?

The typed callback, refresh, delay, cycle, compiler and development guides were
also corrected during the preceding [implemented-slice audit](recent-implementation-documentation.md).

## First runtime review packet — static child ownership

**B007/B004: ownership of independently instantiated static async children.**
Use existing GSX function/component spelling first; avoid a new owner keyword or
manual task subscription API. The example should show which child owns a request
and what is preserved when that child is retired, while its sibling remains valid.

Keep the first contract bounded and explicit. Establish owner identity, captures,
retirement/cancellation and stale-completion rejection before claiming dynamic
lists or general boundaries. Construction completion and mounted lifetime remain
distinct. Shared consumers must not lose their work because one child retires.

Coherence is also explicit: independent owners do not authorize partial publication
of one logical held change. Specify which changes must publish together and which
unrelated work can continue. The earlier page-wide owner was the baseline; the implemented bounded contract
and its evidence are linked below.

Proposed evidence: compile the real example, compare native/Wasm lifecycle traces,
retire a pending child, drain its late completion and verify the sibling's state
and output survive. Public mounting/disposal controls and fallback/children types
need review if the example cannot express them with currently supported syntax.
An internal host fixture must be labeled honestly rather than advertised as a
general language API.

The bounded implementation is now ready for review: [contract](independent-async-children.md),
[actual example](http://localhost:5575/examples/independent-children),
[Learn](http://localhost:5575/docs/concepts/ownership) and
[Reference](http://localhost:5575/docs/reference/ownership). Static child lifetimes,
exclusive cancellation and disjoint/coherent publication are implemented. Dynamic
mounting, DOM removal, slot reuse, shared tasks and boundaries remain open.
Full-project testing awaits review agreement.

## Known issue retained during the pickup

The ToDo explorer can lose a row across Code/Preview while keeping its iframe
document. This remains B113/B007 lifecycle work, with the reproduction in
`build/logs/doc-coverage-todo-retention.log`. Earlier whole-site results are
historical; the current inventory must not claim this issue is resolved. The
standalone app, source viewer and broader async ownership goals have distinct
acceptance contracts.

## Historical inventory review evidence

The site build passes with 75 routes, including 38 documentation pages. Eight
focused Chromium/Firefox checks pass for the two new articles: native rendering,
selected navigation, scroll outlines, article destinations and exact Markdown/GSX
source views. The inventory validator checks navigation sets, B IDs, documentation
routes, source paths and required review fields. The full suite has not been run
for this increment, as requested.

Immutable evidence: [b104-docs-20261211T204313Z](../../results/batches/b104-docs-20261211T204313Z/manifest.json).

## Completed review packet — conditional children and teaching presentation

B007/B010/B011 now includes actual compiler/runtime work, the real conditional
GSX input, Learn/Reference articles and focused publication evidence. B121 removes
incidental class/id attributes from teaching components while shared styles keep
their presentation. B113 separates complete applications into Samples and adds
an exact-source ToDo archive with explicit checkout/toolchain prerequisites.

The current site has 83 routes, 42 documentation pages, 32 teaching examples and
one complete sample, with 23 live previews across the catalog. Sixteen cross-target
lifecycle cases, native sanitizers, ten compiler checks, four Wasm/resumption
checks, fourteen conditional browser checks and eleven teaching/Samples publication
checks pass. Affected existing examples and selected documentation checks pass.
The full project suite and broad integration sweep remain deferred for review.

[Selected evidence](../../results/batches/conditional-samples-20261212T033204Z/manifest.json).
The older ToDo embedded Code/Preview retention issue remains parked.
Next proposed is B005's first Loading boundary: first-readiness fallback and
retention of ready content during refresh. No implementation has started.

## Loading review packet

B005/B122 now has actual compiler/runtime work, Loading.gsx and
`/examples/loading`, Learn `/docs/concepts/loading`, Reference
`/docs/reference/loading`, updated async/ownership guides and R04 partial status.
Twenty-three lifecycle, 15 CLI, nine Wasm/resumption and 18 browser publication
checks pass; the full suite remains deferred. Evidence: results/batches/loading-20261212T043233Z/manifest.json.
Next proposed increment is nested Loading/nearest-boundary readiness under B005;
not started. The SVG replica is a separate explicitly requested B090 task.
