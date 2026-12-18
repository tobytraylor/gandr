# Solid tutorial editor investigation

Investigated December 10, 2026 for B094. Research only; the Gandr editable
playground remains deferred and no implementation is authorized by this note.

Toby's reference is [Writable derived state](https://docs.solidjs.com/tutorial/writable-state).
The web page extraction tool could not open that URL, but direct HTTP retrieval
returned the tutorial HTML and its referenced live assets. Inspected the served
`repl-Dxk9Me1r.js` and `compiler-D0kaU17H.js` bundles and corresponding public
Solid playground sources at revision
`5a106baf9cc03cb2adc0aeb3879bb66c46f840b9`. This is source/asset investigation,
not a browser interaction test or a proof the deployed site uses that exact
repository revision. The key mechanisms below appear in both sources and live
assets. Avoid using the separate old solidjs/solid-repl README as evidence for
today's tutorial pipeline.

## How it works

- **Editor:** CodeMirror 6, embedded as ordinary browser UI. Its file tabs/workspace
  represent virtual source files. See the
  [editor code](https://github.com/solidjs/solid-playground/blob/5a106baf9cc03cb2adc0aeb3879bb66c46f840b9/packages/solid-repl/src/components/editor/codemirrorTabs.ts)
  and [package dependencies](https://github.com/solidjs/solid-playground/blob/5a106baf9cc03cb2adc0aeb3879bb66c46f840b9/packages/solid-repl/package.json).
- **Compilation:** a browser Web Worker handles compilation using Babel standalone
  and the Solid Babel compiler plugin, transforms virtual files and rewrites local
  imports. The inspected live bundle has compiler/formatter workers and a language
  tooling worker. Compiler versions can be selected/downloaded; external libraries
  may require network access. This is browser-local compilation, not a native
  compiler process started per keystroke. See the
  [compiler](https://github.com/solidjs/solid-playground/blob/5a106baf9cc03cb2adc0aeb3879bb66c46f840b9/packages/solid-repl/repl/compiler.ts).
- **Execution:** compiled modules are delivered to a sandboxed preview iframe via
  messages, with import maps and Blob-backed modules. The iframe runs the demo and
  updates its rendered interface. See the
  [preview implementation](https://github.com/solidjs/solid-playground/blob/5a106baf9cc03cb2adc0aeb3879bb66c46f840b9/packages/solid-repl/src/components/preview.tsx).
- **Embedded inspector:** a second iframe loads Chii's Chrome DevTools-derived
  frontend. Chobitsu runs inside the preview and implements part of the Chrome
  DevTools Protocol in JavaScript; the parent relays messages between those frames.
  The inspected assets reference Chii 1.15.5 and Chobitsu 1.8.6. This explains the
  DevTools appearance without opening the user's native browser DevTools window
  or granting a page unrestricted native debugger access. Do not equate this bridge
  with every native DevTools capability. See [Chii](https://github.com/liriliri/chii)
  and [Chobitsu](https://github.com/liriliri/chobitsu), plus the preview source above.

## Implications for Gandr

An editable tutorial can reuse an established editor such as CodeMirror. Editor,
compiler service, runnable preview and inspector are separate pieces. The editable
UI does not require us to implement an editor or ship native Chrome tooling.

The substantial Gandr-specific work is executing its real compilation pipeline
(GSX → Goose → C → Wasm), loading matching host bindings and reporting source-mapped
errors, with cancellation/reset and bounded execution. B094 still needs to evaluate
on-demand browser toolchain downloads versus a separately isolated server runner;
do not assume shipping only gsxc supplies the C-to-Wasm step. Preserve the Cloudflare
execution caveat in deployment-environments.md. A DOM/console inspector does not
automatically supply native Goose source stepping or Wasm debugging.

Reuse the actual source-backed examples and executable-documentation inputs
(B001/B087/B091), with deliberate starter/solution fixtures when relevant. Keep
read-only source and existing live previews available without loading the editor
or compiler toolchain. No editor package or inspector dependency is selected here.

## Preferred guided tutorial layout

Toby selected Solid's guided lesson/editor experience as a likely direction for
Gandr if browser-side compilation proves viable. Show a lesson tree or sequence,
explanatory Markdown, editable starter files and the executing preview together.
Support previous/next navigation, reset and a deliberate solution reveal where
appropriate; use the same checked authored examples/fixtures for documentation,
editor initialization and builds rather than maintaining pasted copies. Load the
editor/compiler on demand and retain a readable lesson if they cannot load.

This records a preferred product layout, not authorization to build B094 now.
Browser src/compiler/toolchain feasibility remains a prerequisite. A reusable editor
library is a candidate; native Chrome DevTools and an embedded inspector are not
requirements for the first tutorial slice.

Pipeline clarification: native Goose builds use C; the pinned browser Goose
backend emits Wasm directly. The earlier GSX → Goose → C → Wasm shorthand above
is not a requirement to ship a C compiler in the browser. A playground still
needs the actual supported Goose-to-Wasm backend and its library/host inputs,
not merely a Wasm build of gsxc.
