# Primary reference implementations

**Svelte added at the next comparison expansion:** Svelte 5.60.2 ([release](https://github.com/sveltejs/svelte/releases/tag/svelte%405.60.2)) uses upstream `keyed/svelte`, including its Svelte 5 runes and keyed each block. Application sources and Rollup/Terser production build are unchanged; the Svelte dependency is pinned exactly and the local package name identifies the adapter. The npm lock and bundle hashes are retained. It joins Gandr, Solid, Leptos, React and Vue in run `20261209T034829Z-a11ae3be` (all six keyed checks and 54 CPU measurements passed); previous runs remain immutable.

**Expanded at the subsequent comparison expansion:** React 19.3.1 / react-dom 19.3.1 and Vue 3.5.47 join Solid/Leptos in the primary comparison group. This supersedes the earlier two-reference policy below. React uses upstream `keyed/react-hooks` with its production Webpack/Babel/Terser build and no React Compiler; Vue uses upstream `keyed/vue` SFC/Vite production build. Application workloads remain upstream; dependency versions are pinned, and Vue's deployment base is changed to `/frameworks/keyed/vue-latest/dist/`. Their npm locks and generated bundle hashes are retained.


The December 8, 2026 comparison policy: compare Gandr with **Leptos and current stable SolidJS**. Older vanilla runs remain archived harness evidence, not primary score tables.

Pinned on this date: **Solid 2.0.5**, `@solidjs/web` 2.0.5 and `@solidjs/babel-plugin` 2.0.4; **Leptos 0.8.23** (0.9.0-rc2 is a prerelease). Sources: [Solid releases](https://github.com/solidjs/solid/releases), [Leptos releases](https://github.com/leptos-rs/leptos/releases). These are local version-updated adapters of the pinned upstream benchmark examples, not official upstream published results. Upstream still pins Solid Next 2.0.0-rc.18 and its prebuilt Leptos 0.7.0 entry. We do not substitute those older builds under a “latest” label.

- `solid-latest` starts from upstream `keyed/solid-next`: workload/application source unchanged, with dependencies upgraded/pinned to the above stable versions. npm lockfile preserves transitive dependencies. Production Rollup/Babel/Terser configuration stays upstream.
- `leptos-latest` starts from upstream `keyed/leptos`. Pin Leptos 0.8.23 and use stable Rust with `csr`/`delegation`; remove the `nightly` feature. Required compatibility adjustments: explicitly dereference randomly chosen strings before joining, pass the selector key by reference, call `.set(...)` explicitly, and read the label through a closure so the template works without nightly callable signals. Retain `template!` row rendering, keyed `For`, per-row labels, selector behavior and upstream workload. Cargo.lock preserves dependency resolution. Release flags retain LTO, one codegen unit and wasm-opt `-O4`.

Execution, reference sources and build locks live in the separate local
js-framework-benchmark fork. This project keeps the saved measurements and
website presentation only. See [the benchmark contract](../../docs/design/framework-benchmark.md)
for the separation and reproduction workflow.

The saved comparison pins are in [comparison policy](comparison-policy.json). These exact pins are intentional; the runner does not silently upgrade dependencies when a new release appears.

The source layouts/word lists are adapted from krausest/js-framework-benchmark, retaining its [upstream license](../../tests/fixtures/collections/table/LICENSE.upstream). Changing a version means rebuilding and collecting a new run, not rewriting historical samples.


## Wasm size

The website delivery table reports raw and compressed sizes from saved matched
Gandr and Leptos artifacts. It is not a new build or a universal language-size
claim. Source/run hashes and exclusions remain in the immutable result manifests.

The source checkout keeps published raw statistics and original manifests.
Website builds validate that compact data, not all separately archived browser
recordings and binaries. See [evidence retention](../../docs/design/evidence-retention.md).
