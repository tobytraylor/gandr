# Source-backed compilation examples

The compilation teaching area is built by
`scripts/build-compilation-examples.py`. It uses the real `scripts/gsxc`
compiler and never hand-writes the generated model or owner/frame modules.

The synchronous Counter example starts from the canonical
`examples/reactivity/Counter.gsx`, emits `counter_model.goose` and
`client.goose`, then runs a native Goose fixture against that generated model.
The fixture commits event `0` and asserts the actual generated HTML contains
count `3` and doubled value `6`.

The async parent/child example starts from
`examples/compilation/AsyncParentChild.gsx` and uses the canonical request
pipeline in `examples/compilation/Requests.gsx`. Its generated task module shows
the parent `summary` input, two `Metric` instances and a different `Profile`
input becoming separate generated task slots. Calls are dispatched when their inputs are ready; retained branch
and side-effect barriers remain compiler/runtime rules. The artifact is a
bounded static async profile—not arbitrary dynamic child ownership, general
async SSR streaming, or automatic hoisting of every function.

The output `build/compilation/manifest.json` records exact source paths,
generated paths, SHA-256 hashes, compiler identity and the source projection
used by viewers. A projection is copied from the canonical input only during
the build and is hash-checked; it is not a second authored source file.

The async native fixture records eight external starts before any completion,
completes them out of order, and asserts every accepted completion. The
published values are `14`, `54`, `94`, and `134` before the generated
`model::html` call. This is an execution trace of the current static profile,
not a claim that arbitrary dynamic children or streaming SSR are supported.

For a direct language comparison, `examples/compilation/sequential.js` awaits
the two injected requests in sequence, while `parallel.js` starts both through
`Promise.all`. `tests/compilation_requests.mjs` uses deferred requests to verify
dispatch order and the equal `(first + second) * 2` result. This demonstrates
one scheduling choice; it does not claim that Solid or another JavaScript
framework cannot parallelize the same work.

Run the focused proof with:

```sh
python3 scripts/build-compilation-examples.py
```


The optional contributor check `node tests/compilation_wasm.mjs` compiles the
same trace fixture to Wasm, supplies an in-memory write-file capability and
compares its actual trace and final HTML byte-for-byte with the native run.
It records fixture/Wasm/trace hashes under `build/classes-ui-batch`. The site
builder itself does not require Node for this check. The fixture keeps its
large component-state record at module scope, as the generated browser client
does, rather than consuming an extra local activation-stack copy.


Dependent-child handoff was checked separately during the walkthrough review:
`build/classes-ui-batch/check-dependent-wakeup.py` compiles a parent async
signal passed as a child's input. Only parent requests3/4 start initially.
Completing them produces parent value14 and starts the child's requests14/15
inside the same completion service call, before rendering, flushing, clock
advancement or another event-loop turn. The child program is already running
before the host drains its start commands. Runtime cleanup commands are
separate from I/O starts. Final coherent values are14/58. See the retry log and
actual generated owner/probe under build/classes-ui-batch/dependent-wakeup.
This is eager dependency handoff, not a promise of immediate visible output:
coherent publication and Loading/Reveal still govern visibility. Current
scheduling uses bounded readiness scans rather than a general targeted ready
queue. No scheduler/runtime change was necessary for this proof.


December15 comparison probe found a conservative intermediate-value barrier:
first=fetchNumber(id), formatted=first*2, second=fetchNumber(id+1) currently
starts the second only after first. B215 is addressing that compiler limitation;
retain this finding until actual native/Wasm start-order evidence proves a fix.
Do not infer arbitrary automatic code reordering from the adjacent-let example.


December15 correction: B215 now removes that unnecessary pure-intermediate barrier.
`tests/automatic_async_let.py` and its Wasm harness observe starts10/11 before
either completion, with final value10. Separate argument/record readiness probes
also retain overlap. Both operands of pure non-short-circuit expressions are
serviced for readiness; logical short-circuit, ordinary if and explicit await
remain barriers. This is an execution-order proof, not a latency benchmark.
