---
title: "Testing and examples / Gandr"
description: "Keep displayed source tied to the code that actually builds and runs."
eyebrow: "BUILDING APPS"
---

# Testing and examples

Check the source, then exercise the behavior that matters in the browser.

## Check an application change

Run [`gandr check`](../../reference/compiler.md#build-and-check) from the
project root first. Then open the affected page in the development server and
exercise the change. For a route edit, load its URL directly and follow an
incoming link. For an interactive change, check the initial HTML, then use the
control and verify the result after browser activation. For an async change,
also cover a failed request and a response arriving after the input changes.

[Router setup](../routing/setup.md#check-the-route-in-the-browser) walks
through the route case. For an automated browser test, start with the user
action and assert its visible result. Native and Wasm parity checks answer a
different question about the computation on each target.

## One authored source
Website examples are read from their real source files. The catalog selects the source view and an applicable live preview. New capabilities should update the example, public catalog and meaningful verification together.

## Executable documentation
Selected documentation and comment examples declare compile, run, reject or skip behavior. Run examples can assert output. Goose owns extraction and verdicts; Python orchestrates process capture and publication. Coverage is selected, not every fenced block automatically.

## Browser and target checks
Native/Wasm parity checks compare assertion output. Browser checks verify activation, DOM identity, stale work, cancellation and no-refetch resumption where applicable. Sanitizers provide separate native evidence. A compile pass does not prove that an interactive example behaves correctly.

## Verification labels

The explorer distinguishes a source-only display, a preview without a linked
receipt, and verified target-specific evidence. A live preview can have passing
browser tests while its stronger publication receipt is still unlinked.

The boolean callback and refresh examples now use declared-source-input plans:
Goose fingerprints the authored entry, helpers, compiler/runtime roots and test
orchestration. Builders recheck the plan after success; publication validates
the source plan independently, the exact required tests and the actual public
Wasm/artifacts. Changed helper code, omitted tests or stale artifacts reject
publication. Existing legacy receipts retain the narrower
primary-source-and-listed-artifacts label. This is selected coverage, not a
complete project import graph or proof for every example.

The [shipping estimate](../../../examples/reactivity/examples/ShippingEstimate.gsx), [derived cart](../../../examples/reactivity/examples/DerivedCart.gsx) and
[live props](../../../examples/reactivity/examples/ReactiveProps.gsx) examples also have these stronger associations.
Their existing native/Wasm behavior checks and Chromium/Firefox interactions are
paired with served-module and exact Source comparisons. The authoring files are
the same files used by the build and displayed on the site.

## Multi-file project sources

Complete projects such as [ToDo](../../../examples/apps/todo/README.md) show the real build/configuration
and component files as filename tabs inside Code. Preview runs the actual app;
switching views retains the selected source file and the preview state. Displayed
files come from the project's authored sources rather than copied snippets.

## Tools to try
See [executable comments](../../../examples/documentation/Samples.goose), [formatting](../../../examples/formatting/Readable.gsx) and the [compiler commands](../../reference/compiler.md). The normal correctness suite does not run lengthy precision benchmarks.
