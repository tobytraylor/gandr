# FTLC feasibility for Gandr native builds

December28, 2026. User-requested installation, functional evaluation and a small
exploratory compile comparison; no compiler migration.

The isolated installation and artifacts are in
`/home/toby/dev/gandr-research/ftlc-evaluation/`. FTLC **0.5.3**, repository
commit `48c7655ab593d9dcc4db158b709341d89e688f54`; compiler binary SHA-256
`ac8ff1d2053de2fad012e7190e9028962f039d4baf40acad41d4951e44755af0`.
The project is MIT-licensed; retain its bundled library notices as well.
Normal Goose/Gandr tools and compiler selection are unchanged.

Follow-up: source-linked **Goose → C → native** and an extension for
**Gandr → Goose → C → native** now pass focused proofs. The latter builds and
runs the core native application server with source-built libuv and codecs.
Browser Wasm and general application/profile compatibility remain separate;
the earlier investigation below is retained as history.

## Functional findings

- Ordinary C hello compiles and runs.
- A 320 KiB Goose-emitted C hello fails unmodified: FTLC advertises
  `__has_builtin(__builtin_stack_address)` but rejects the builtin call.
- A research-only copy selecting the runtime's existing fallback stack check
  compiles and prints the expected result. The stack check remains present;
  this is not qualification of a modified runtime or a supported backend.
- FTLC's documented no-prebuilt-library/static model conflicts with the
  current native server's libuv linkage and runtime-loaded Brotli/gzip modules.
  It is not a drop-in replacement for the server build.

FTLC defaults to `-O3` and a Haswell target; a future comparison must explicitly
match optimization and architecture flags. Its compile cache is separate from
Gandr/Goose cache reuse. A passing hello does not establish compatibility with
larger generated programs.

## Exploratory compile/link result

Both compilers built the same research-only generated C with the fallback stack
check selected, `-O3 -march=x86-64 -static`, without compiler-cache reuse.
FTLC's `FTLC_NOCACHE=1` is recognized by its inspected driver. Three builds per
compiler produced identical program stdout.

| Compiler | Median compile + link | Observed range | Executable bytes |
| --- | ---: | ---: | ---: |
| GCC 13.3 | 226.62 ms | 223.96–231.27 ms | 948,328 |
| FTLC 0.5.3 | 33.71 ms | 33.40–36.30 ms | 42,176 |

This is a small generated hello under concurrent development, with GCC samples
followed by FTLC samples, not a quiet-machine or balanced-order benchmark.
FTLC uses its own static runtime; executable size also reflects different
libraries/linking. The result is promising for this fixture but says nothing
about server compatibility, full Gandr builds or generated-program performance.

Raw evidence: `compare/raw.log` in the research workspace, SHA-256
`c3b9efc96d7afabb9cee46483d0241e5f5af01cbeafbf84d74f27e60d90217e4`.

## Next useful step

Resolve or report the builtin feature-detection mismatch upstream, then test a
representative standalone generated program without unsupported link features.
Only if that works should a larger quiet-machine comparison measure C
compilation and linking separately against the existing compiler, with output
correctness and runtime behavior preserved. Do not rewrite the server/dependency
model merely to obtain a compiler timing.

[Starting guide](https://github.com/rysana-os/ftlc/blob/master/docs/start-here.md),
[scope B360](../roadmap/B360.md), B248/B249 native compiler comparisons.

## Plugin embedding review

December28 follow-up, source inspection only; no plugin was built and no
compiler/library migration was started. Inspected the pinned FTLC checkout's
`docs/plugins.md`, `plugins/build.sh`, `src/plugin/plugin.h`, provider expansion
in `src/driver/main.cpp`, and dependency tracking in `src/support/track.h`.
The [upstream plugin guide](https://github.com/rysana-os/ftlc/blob/master/docs/plugins.md)
describes the same mechanism as experimental.

Plugins are C++ functions compiled into a custom FTLC executable, not libraries
loaded into the standard binary. A provider can claim `.goose` or `.gsx`, receive
file bytes, emit checked C++ declarations and report foreign-source diagnostics.
Other hooks inspect declarations and emit auxiliary files. This is a plausible
integration point, not an existing compiler-embedding interface.

| Integration | Feasibility and work |
| --- | --- |
| Invoke existing compilers | A trusted custom adapter could invoke pinned `gsxc`/Goose tools, or use the existing Gandr compiler service. This keeps separate processes and needs explicit generated-input/dependency handling; it is orchestration, not in-process embedding. |
| Embed Goose | Goose's compiler is C++, so source-level integration is plausible. Extract a compile-to-C interface from its driver, preserve imports/type/lifetime checks, and return diagnostics rather than owning process execution. Compiling that source under FTLC remains untested. |
| Embed Gandr | Gandr is Goose. Its generated C/runtime could in principle be compiled into an adapter, but the current CLI has global compilation state and process-exit error paths. It needs a callable/resettable interface, runtime initialization, and concurrency isolation. |
| Embed both | Possible in principle: GSX to Goose to C to FTLC. It combines both adapters plus runtime/C-helper/target handling; the plugin mechanism does not remove any language stage or prove a build-time saving. |

Important constraints:

- Provider output is lexed as declarations. Its expansion code rejects general
  preprocessor directives (with a narrow supported-header exception). A complete
  Goose-generated C translation unit, including its runtime/preprocessor setup,
  cannot simply be pasted into `Out::code`. Native C/C++ compatibility, entry
  points, initialization and multiple-module symbol identities need handling.
- Providers receive the imported file, but the public callback API supplies no
  general dependency-reader/context for a second compiler. Goose/GSX imports,
  capabilities, standard-library files, tool versions and configuration must
  also invalidate results. Arbitrary file reads or subprocesses are not
  automatically covered by FTLC's internal `Track` recorder. Disable caching
  until that closure is accounted for rather than risk stale compiler output.
- Hooks may run concurrently and must not throw. Existing global compiler state
  and process exits are unsuitable without adaptation. Gandr already has a
  Linux resident service (`packages/compiler/service.goose`) that preserves
  request isolation with private children and selected parsed-prefix reuse;
  measure against that, not an assumed cold CLI for every page.
- Native plugins execute as trusted compiler code; this is not a sandbox or a
  package installation mechanism. Keep installation data-only. Explicit builds
  must choose trusted, pinned compiler code and preserve the proposed restricted
  build boundary in [build-integrations.md](build-integrations.md).
- This does not solve FTLC's prebuilt/shared-library restrictions or replace the
  separately pinned Goose-to-Wasm pipeline. Browser artifacts and their inputs
  remain separate outputs even if an adapter coordinates them.

Reuse recommendation: retain the existing compilers and build caches first.
If FTLC compatibility proves useful, evaluate a small explicit adapter before
embedding either compiler. Consulted Awesome Goose and Goose Index; no existing
adapter was selected, and no equivalent parser/typechecker should be rewritten
as a plugin. At this review no integration had been implemented; the subsequent
native-only source-linked proof below is narrower than embedding Gandr too.

## Self-contained Gandr toolchain objective

Toby clarified the goal after the plugin review: potentially ship one executable
that encompasses Gandr, Goose and native C compilation, through source inclusion
or embedding. The objective is a complete build-tool distribution, rather than
adding foreign-language syntax to FTLC. Coordinate B082 distribution with B360;
this direction does not select FTLC or authorize a production toolchain switch.

Proposed consumer contract: from a project root, `gandr build` uses the toolchain
carried by that executable, without separately installed Goose, GCC/Clang,
Python or Node. Carry the required standard-library/runtime sources, headers,
framework resources and supported native dependency sources too. Pin their
identities together. A normal Gandr application also needs browser Wasm, so the
matching Goose-to-Wasm backend must be included or explicitly excluded from an
initial native-only proof. A native-only proof is not a complete app builder.
The operating-system/architecture baseline remains explicit; one portable
artifact per supported platform is different from one universal executable.

Two implementation levels are worth distinguishing:

1. One distributed executable containing pinned tool/resource payloads, with
   immutable content-addressed private extraction when execution or file-based
   inputs require it. Internal compiler stages may still use child processes.
   This can meet the distribution goal without first making every compiler a
   reentrant library; it must be described as an embedded toolchain with runtime
   extraction, not a zero-extraction or entirely in-process compiler.
2. A combined executable linking callable Gandr/Goose/C compiler stages from
   source. This removes separate tool processes where feasible but needs the
   embedding adaptations described above. FTLC plugins are one possible adapter
   mechanism, not a prerequisite or a guarantee of lower build latency.

Keep installation data-only; unpacking/executing embedded tools belongs to an
explicit build invocation. Preserve declared inputs, cache invalidation, source
diagnostics, output isolation and independent browser/native targets. The build
tool's packaging and the produced server's dynamic codec/runtime dependencies
are separate contracts; neither becomes self-contained automatically because
the other is embedded. No packaging or prototype changes have been made here.

Toby further clarified the preferred approach: source-level integration, not
bundled Python/Node or a collection of embedded compiler executables. Python
and Node are not proposed components of the distributable compiler. Build the
Gandr compiler from its Goose source (bootstrapping to generated C), and adapt
the Goose and selected C compiler sources into callable stages of the final
native tool. The bootstrap tools belong to building the toolchain itself, not
to its consumer requirements. Merely packing compiler source text would not
achieve this: the shipped executable must contain the compiled compiler stages.
Standard-library/header/framework source resources may still be shipped as
data where compiling applications requires them. The payload/extraction option
above remains an architectural comparison, not the preferred implementation.

### First milestone: Goose to native in one compiler

Toby proposed starting with Goose to C to a native executable, before adding
Gandr. Keep that first proof in the sibling research workspace. Reuse Goose's
existing parser/type/lifetime checker and C generator; connect a source-built
embedded C backend (FTLC is the current candidate) without requiring an
external C compiler executable. Carry the standard-library/runtime/header
resources needed for the selected proof. No Python/Node or Gandr frontend is
part of this milestone, and no default compiler migration is implied.

There is already useful precedent: pinned Goose v2026.6 compiles generated C
in-process with bundled TinyCC for `goose run` (`src/jit.h`). That path targets
memory, supplies runtime/native symbols from the host and uses adjacent support
resources. Its existence does not mean current `goose build` can write a
self-contained executable without an external compiler. Reuse its integration
patterns where applicable; distinguish in-process execution from producing a
standalone artifact and from optimizing generated code with FTLC.

Minimal acceptance: build and run one representative standalone Goose program
using the combined tool without external Goose/C compiler installations;
retain a source-located rejection for one invalid Goose program. Preserve all
normal language/runtime safety checks. Verify the output runs independently
of the compiler process. Start without libuv, compression, database, browser
Wasm or Gandr packaging; those are later compatibility steps. No new timings
are needed until the combined path works. This was the initial milestone
proposal; the following pass records its actual result.

### First native prototype — passed

The implementation was initially at
`/home/toby/dev/gandr-research/goose-ftlc-native/`, then moved to its own project
at `/home/toby/dev/ftlc-goose/`, with source recipe, upstream
archive, bootstrap package hashes, private changes, logs and `qualification.json`.
It builds one Linux x86-64 `goose-native` executable containing source-compiled
Goose and FTLC stages. There are no embedded compiler executable payloads.
The CLI supports `build SOURCE.goose [-o OUTPUT]` and `check SOURCE.goose`.

- Goose v2026.6 source archive SHA-256:
  `310b99af2f80c3ec87417c8e3141dd89735492a56730366a0dee119d2910f0e9`.
  Its parser, type/lifetime checker, optimizer and C generator are reused.
  The research driver renames the entry and substitutes an explicitly rejecting
  JIT stub; native output is the only implemented execution path.
- FTLC 0.5.3 source uses two private changes: an extern-C entry name and the
  `__has_builtin` correction for unsupported `__builtin_stack_address`.
  FTLC's own `-c` format is not host-linkable. Instead, its source was compiled
  with GCC14 into a conventional object and linked with the Goose frontend.
  GCC14 was unpacked locally as a bootstrap tool; it is not in the artifact,
  no package installation scripts ran, and the system compiler was not changed.
- Seventeen Goose standard-library source modules are carried as data and
  extracted to a private request scratch directory. Runtime/header resources
  are supplied by the source-built stages. Each stage runs in a private child
  calling a linked entry function, without executing another compiler binary.
  This isolates existing global state and process-exit error paths; it is not
  a newly reentrant compiler library.
- A relocated copy built an unchanged Goose program containing records,
  growable storage, slices and a loop with `PATH=/no-external-tools`, then its
  standalone output printed `total=55 first=1 count=5`.
- A local-slice escape was rejected at `invalid.goose:5`, naming the expired
  local owner and its lifetime rule. The prior successful output's hash was
  preserved. Normal language checks and generated runtime debug checks were
  retained; generated application C was not patched to obtain the pass.

The compiler is a static ELF without an interpreter, 73,382,216 bytes in this
unoptimized bootstrap build, SHA-256
`d9616d1da902e467ace601110590d15424c18382a2ce65ffda34a841cdc69341`.
The selected static output is 51,840 bytes. This is not a compiler size or speed
optimization result. Python build/proof scripts are contributor orchestration,
not dependencies of the delivered compiler.

Limits: no Gandr frontend, browser Wasm, libuv/compression/database integration,
general native-package builds or JIT. Standard-library extraction remains;
zero-extraction is not claimed. The static link retains a glibc warning about
general Goose `dlopen` code; that path is not exercised or qualified. Broader
compatibility and distribution remain open; no normal SDK/toolchain, website,
commit or publication was changed for this prototype.

Source availability does not mean the compiler is written entirely in C or
Goose: Goose's compiler is C++, its runtime is mostly C, and its standard
library is Goose. The frontend/backend object files in this proof are compiled
from their available sources. The final static link also uses the bootstrap
system's prebuilt C/C++ support archives; those libraries were not rebuilt from
source here. Optional precompiled native packages in an official Goose SDK are
not part of this proof. No claim that every byte of the toolchain was rebuilt
from source or that arbitrary SDK packages work is implied.

### Memory handoff and project split

At Toby's request the prototype was moved, without copying its source tree, to
`/home/toby/dev/ftlc-goose/`. No Git repository was initialized and no commit was
made. The former research path contains only a relocation note. The new project
has its own README, agent instructions, maintainer build/check entries, pinned
sources and proof records. Its current executable is named `ftlc-goose`.

The next focused pass removes the initial file-based handoff:

- Goose's existing SourceProvider reads bundled standard-library source from
  memory, loading only modules requested by the program. It no longer extracts
  seventeen files per request.
- The C generator moves its assembled string to the adapter instead of writing
  a generated C file. FTLC's new private memory entry borrows that string for the
  whole call; its ordinary preprocessor still copies into its working buffer.
  This is no generated-source disk I/O, not a fully zero-copy compiler.
- One isolated worker calls both linked stages sequentially. Global state and
  exit paths remain contained; this removes the initial second worker without
  claiming that either compiler is reentrant.
- The final executable candidate is written beside its destination and renamed
  only on success, removing the old cross-directory executable copy. Failures
  clean the candidate and preserve the existing executable.

The same focused valid-program/lifetime-error proof passes with no external
tools on PATH. The trace records 264,926 generated C bytes, one requested builtin
module and one worker. No generated-C file, extracted stdlib tree or leftover
candidate appears. Evidence is `proof-memory/qualification.json` in the project.
After the shared-core extraction, the repeated standalone proof records static
compiler SHA-256
`01fe015d896e90e5cf40b5727329f825ee5e27dca844f9d65c332d8517569597`.
It is 73,364,048 bytes with the bootstrap objects still unoptimized.

This pass removes known operations; no speedup measurement is claimed. At this
stage FTLC result caching remained disabled until transitive inputs were tracked.
A release-optimized compiler build, representative measurement, a correct result cache
and resident/watch reuse remain candidates. The subsequent Gandr extension is
recorded below.
The binary-library restriction is specific to the FTLC backend: conventional
GCC/Clang objects, archives and shared libraries cannot be substituted for
source-compatible dependencies. FTLC's own intermediate-object format is a
separate possible caching mechanism, not proof of general binary-library support.

### Gandr extension and source-built native server — passed

The sibling project now exposes a reusable `compiler_api.h` / `compiler_api.cpp`
core, shared by the original `ftlc-goose` CLI and
`extensions/gandr/gandr-native`. Gandr extends that project rather than copying
its compiler implementation. Its frontend is compiled from the canonical Gandr
Goose source, with a small embedding entry that captures generated modules.
One isolated worker calls the Gandr, Goose and FTLC stages. Generated Goose and
application C remain in memory; normal type/lifetime/runtime checks remain.
The standalone Goose proof still passes after the shared-core extraction.

The extension bundles a versioned source resource closure: framework/runtime
Goose, the matching SDK header, libuv 1.48.0, Brotli 1.1.0 encoder sources and
the existing goose-compress gzip/zlib module and C shims. Explicit builds
materialize and verify that source bundle in a private cache; this is not a
zero-extraction claim. The core server build compiles 66 C source inputs along
with the generated application C. It does not consume prebuilt libuv/codec
archives or invoke another C compiler. Canonical transport headers have opt-in
`GANDR_STATIC_BROTLI` / `GANDR_STATIC_GZIP` bindings; normal dynamic paths remain.
The gzip module retains its separate Goose runtime and reentry guards.

The relocated compiler built the actual core native application host with
`PATH=/no-external-tools`. On reserved test port 5589, health and SSR passed;
gzip, Brotli and zlib-wrapped HTTP deflate responses independently decoded to
the uncompressed response. A source-located derived-signal assignment rejection
preserved the prior executable. The owned test server was stopped afterward.
Matching browser assets were built with the separate pinned Goose-to-Wasm
backend; no embedded browser backend or browser execution is claimed here.

Evidence: `/home/toby/dev/ftlc-goose/extensions/gandr/proof-packaged/qualification.json`,
SHA-256 `78407172278c0556636baf653ae9d29509f294676f5d86ea79e1fd481148fd5e`.
The unoptimized-bootstrap compiler is 82,659,560 bytes, SHA-256
`984fb70d96077edb3bb8d6b2f91af0a595a8a59e970111f3aa5121e62cfa9ef3`;
the selected static server is 1,274,048 bytes. No full-pipeline speedup was measured.

A separate optional SQLite 3.45.1 compatibility control also passes: FTLC
compiles the full amalgamation, unchanged Gandr async SQLite worker and libuv
sources, then executes a small parameterized read/write. No prebuilt SQLite
library or `SQLITE_OMIT_*` flags were used. This is not yet bundled optional
database support in `gandr-native`. See the sibling project's
`extensions/gandr/native/sqlite/sqlite-ftlc-recipe.json` and compatibility note.
Optional libsodium/auth support remains unqualified.

This qualifies one synchronous GSX application and the core server closure,
not all compiler profiles, the entire website, arbitrary native packages or a
complete SDK release. The compiler's own bootstrap still links system C/C++
support archives. Optimized bootstrap objects, compiler caching, resident reuse,
browser-backend embedding and broader compatibility remain open. No normal
toolchain selection, Git initialization/publication, deployment or live website
replacement occurred.

### Incremental compilation granularity

Goose currently assembles one C translation unit per entry program from its
loaded Goose packages. It does not emit an independently updated C file for
each imported Goose module. Our `--standalone` adapter also includes the runtime
in that in-memory C unit; ordinary Goose can emit a separate runtime. Native
C dependencies remain separate source inputs. A page/application entry is a
program boundary, not a claim that the entire website becomes one C file.

This is coarse for whole-input/object caching: a small application change
changes the generated unit. However, pinned FTLC also implements a function-code
cache keyed by lowered code and relevant dependencies, so one large input does
not inherently prevent all backend reuse. Frontend work and affected function
dependencies still matter. The requested checkpoint below now demonstrates
native reuse on a small Goose program, without measuring build-time gains.

The initial adapter forced caching off and marked memory input uncacheable.
Toby subsequently authorized the first two recommendations: identify memory
inputs/dependencies correctly, then qualify a one-function edit with FTLC's
existing cache. The following checkpoint records that work. Separating the
stable runtime remains a later candidate. Per-package Goose code generation
would be a larger design involving shared types, generic specializations,
globals and optimization boundaries; it was not started.

### Cache identity and changed-function checkpoint — passed

The sibling project's adapter now respects explicit `FTLC_CACHE=1` and
`FTLC_NOCACHE=1`; caching remains opt-in. Its memory input has a content-hashed
dependency identity, validated from the current borrowed bytes before cache
lookup and when read. It never substitutes a same-named disk file. FTLC's
existing compiler-build/target/option identities and physical source/header,
probe and directory dependencies remain in use. Goose checking and C generation
still run before native lookup; no Goose frontend cache was added.

Temporary executable candidate names are excluded from the embedded result
identity. Replay is restricted to the current single executable, redirected to
the fresh candidate before atomic publication. Plugin and dependency-sidecar
output modes retain conservative restrictions. FTLC's no-plugin emitter flag
needed explicit handling; no stale candidate/output directory is replayed.

One focused `check_cache.py` fixture qualifies:

- A cold build, then an unchanged native result hit with the identical artifact.
- A small imported Goose-function edit: 119 cache matches verified against
  freshly generated machine code, explicitly including unchanged `stable_g`.
- Another small edit with verification off: the ordinary cache-reuse path
  matches that unchanged application function and produces the updated result.
- A same-length physical header edit with restored mtime: native output
  invalidates even though the generated-C identity is identical; its next
  unchanged build hits again. An uncached control produces the same output.
- A source-located invalid edit to the same entry preserves the last executable;
  temporary candidates are cleaned and generated C stays in memory.

The proof records two whole-result hits and four native cache misses. FTLC
verification regenerates matched code for comparison, so its reported generated
count includes verification work and must not be interpreted as a count of
newly compiled functions or as a warm-build speed measurement.

Evidence: `/home/toby/dev/ftlc-goose/qualification-cache.json`, with the dated
`proof-cache/20261229T063747.735700Z/qualification.json` report, SHA-256
`cf85893671241522979d74506f7793579399221672dee4e235e4379bb83a708e`.
The qualified compiler SHA-256 is
`9af98838f40fa7cb43a7ecbfddb69fe63b526037217efbc369222b7a248fa38c`.
Before-change sources, the final narrow source diff, failure logs and per-step
outputs are retained in the sibling project. No Git repository was initialized.

This completes the requested steps-one-and-two checkpoint for standalone Goose.
The retained Gandr server compiler was not relinked or cache-qualified at that
checkpoint. Toby subsequently authorized the representative measurement below.
Runtime separation, native-dependency intermediate reuse and per-module C
output were not started.

### Representative cold, unchanged and edited builds — measured

December29 follow-up, with fresh user-confirmed idle time. Three sequences per
workload ran sequentially on logical CPU0, without CPU isolation or clearing OS
page caches. Cold means an empty FTLC cache and, for the server, empty source
resource cache. Normal reuse was enabled and verification was off. The compiler
implementations remain unoptimized `-O0` bootstrap objects; emitted native code
uses `-O3 -march=x86-64`. These are measurements of this prototype, not a
release-optimized compiler or a comparison against GCC/Clang.

Workloads: the actual Gandr formatter's bounded source closure, and the existing
small GSX app linked to the real native application host plus all 66 native C
inputs. The small edits change a formatter usage string and GSX count 2 to 3.
Canonical sources remain unchanged. The server UI is deliberately small; this
does not measure the full website or a browser build.

Median wall seconds, with observed range:

| Workload | Cold | Unchanged | Small edit |
| --- | ---: | ---: | ---: |
| Gandr formatter | 0.826 (0.797–0.837) | 0.225 (0.221–0.226) | 0.469 (0.447–0.515) |
| GSX app + native server | 5.256 (5.254–5.983) | 0.255 (0.234–0.287) | 2.852 (2.781–3.065) |

The formatter edit reuses 185 functions and generates six; its Goose and FTLC
stages each take about 0.231s. The server edit reuses 699 functions and generates
60. Its remaining FTLC work is chiefly lex/preprocess (0.365s), parse/typecheck
(1.287s), and optimization plus machine-code generation (0.890s). Native lowering
takes 0.049s and final output writing 0.006s. These phase medians are independent
and need not sum exactly to the median invocation wall time.

For an unchanged server, the native stage takes about 0.008s: whole-result reuse
bypasses native parsing/code generation. Source bundle validation is about
0.148s and Goose checking/generation 0.088s; GSX generation is about 0.005s.
Those dominate the remaining unchanged-build cost. Edited-server Goose work is
about 0.079s, so per-module Goose C output is not the obvious first intervention
for this selected workload. The existing function cache is useful, but it does
not eliminate native frontend and remaining optimizer work on edited inputs.

Opt-in `GOOSE_BUILD_TIMINGS=1` records stage boundaries without passing FTLC's
normal timing flag, which disables caching. The raw FTLC JSON field `optimize`
includes machine-code generation; its `codegen` field is final output writing.
The report supplies precise labels. No timing verification/regeneration was
enabled. All unchanged outputs matched their cold artifacts; edited outputs
changed. Formatter behavior, native health and SSR values 4/6 passed outside
the timed intervals. Prior browser assets only satisfy native host startup;
no browser resumption is claimed. The owned 5589 listener was stopped.

The original report stopped after all 18 timing samples because its final
socket probe lacked address reuse after the earlier owned server closed. Only
that final HTTP check was rerun after correcting the probe. The failed report
and every original timing remain intact; the finalized report records the
correction rather than silently replacing a measurement.

Evidence: `/home/toby/dev/ftlc-goose/benchmarks/native-build/qualification.json`
and `runs/20261229T070200.207206Z/report-finalized.json`, SHA-256
`e20bb3939c795e74c39079c769d9a017556765b4d672d1eaea6bf54fb6ac39ed`.
The same run retains exact compiler binaries, raw stage/cache counts, source
identities and logs. No normal toolchain, website, Git publication or deployment
was changed.

Next proposed B360 increment: evaluate a release-optimized compiler build before
committing to a structural redesign, then remeasure the same small cases. If
native frontend work remains significant, stable native-dependency intermediate
reuse is a more directly supported candidate than splitting Goose modules.
Keep runtime/module separation deferred; no follow-up implementation was started.

### Optimized compiler rebuild — measured

Toby authorized rebuilding the compiler implementations with optimization. The
separate `optimized/` directory now contains both compiler binaries and reusable
objects; baseline objects/binaries remain intact. All implementation components
use `-O2`, including the Goose frontend, FTLC backend, adapters/resources and
Goose-generated Gandr frontend. No LTO, fast-math or assertion-removal flags
were added. Generated application code keeps `-O3 -march=x86-64` and Goose
runtime checks. Source/library closure and benchmark fixtures are unchanged.

Three samples per case used the same runner and idle-machine policy. The two
compiler variants were measured in separate runs, not interleaved. Median wall
seconds:

| Workload/case | Earlier `-O0` compiler | `-O2` compiler |
| --- | ---: | ---: |
| Formatter cold | 0.826 | 0.166 |
| Formatter unchanged | 0.225 | 0.039 |
| Formatter small edit | 0.469 | 0.095 |
| Native server cold | 5.256 | 1.201 |
| Native server unchanged | 0.255 | 0.039 |
| Native server small edit | 2.852 | 0.822 |

**Both columns use the combined FTLC pipeline.** This compares optimization of
the compiler implementations themselves, not FTLC against the previous separate
Gandr → Goose → system C compiler workflow. That full end-to-end comparison has
not been measured in this table. The native-stage comparison below now measures
the original workflow separately; browser/full-site builds remain outside it.
The earlier generated-hello GCC/FTLC experiment does not establish that
comparison either.

Reuse counts remain 185/six for formatter edits and 699/60 for server edits.
The optimized server edit spends about 0.578s in native preprocessing/parsing,
0.163s in optimization/machine-code generation, and 0.016s in Goose. Unchanged
server source validation falls to about 0.009s; Goose is about 0.015s and native
replay about 0.006s. The observed improvement is roughly 3.5–6.5x across these
selected cases; this is not a general framework/backend ranking or a full
website/browser measurement.

The existing focused cache/lifetime proof passes against the optimized Goose
compiler, including byte verification of cached application code and ordinary
reuse, header invalidation and output preservation. The optimized Gandr frontend
also rejects a source-located derived-signal write without replacing the prior
server. Formatter behavior and cold/edited native health/SSR passed; the owned
test listener stopped. Both compiler binaries are retained with source/build
identities. Normal toolchain selection, Git and deployment remain unchanged.

Evidence: `/home/toby/dev/ftlc-goose/optimized/qualification.json` references
`benchmarks/native-build/runs/20261229T072348.611890Z/report.json` (SHA-256
`bc40e4a9e160ed35cf9675fc82834f2cbeda766a9203974224634151b69772ae`)
and `comparison.json` (SHA-256
`c77c5b33a30b659a17e9f89e73ad74701fd80e10f22965a5eac182b1e2ec33f1`).
The one-time bootstrap commands/durations are in `optimized/build.json`; those
minutes are distinct from the application build times above.

Bundling does not require rebuilding FTLC for every Gandr change. The compiled
backend object can be reused when only a frontend/adapter changes, then relinked.
This pass rebuilt it because its own flags changed. At that checkpoint the
optimized bootstrap script explicitly rebuilt all components. The later
incremental bootstrap below now automates object/link selection.

Server libraries are carried as **source data**, materialized in the versioned
filesystem cache, then compiled/linked into each output server with FTLC cache
reuse. They are not active server libraries linked into the compiler. Separately
precompiled native-dependency intermediates remain a proposed next increment.
Normal upstream Goose ships `.goose` standard-library files on the filesystem;
this prototype instead carries its 17 builtin modules as source resources read
from memory. It does not change upstream SDK layout or settle final Gandr SDK
packaging. No runtime/module split or dependency precompilation was started.

### Original Goose/GCC workflow versus combined FTLC — measured

Toby requested this comparison separately from the compiler's `-O0`/`-O2`
rebuild. Three user-confirmed-idle samples per case now compare the official
pinned Goose compiler and GCC 13.3 with the optimized combined FTLC tools.
Workload and pipeline order alternate between samples; each trial runs cold,
unchanged and small-edit cases in that order. Median wall seconds:

| Workload/case | Original Goose/GCC | Combined FTLC | Original / FTLC |
| --- | ---: | ---: | ---: |
| Formatter cold | 2.412 | 0.182 | 13.3x |
| Formatter unchanged | 1.327 | 0.044 | 30.4x |
| Formatter small edit | 1.311 | 0.094 | 13.9x |
| Native server cold | 5.027 | 1.348 | 3.7x |
| Native server unchanged | 0.383 | 0.040 | 9.5x |
| Native server small edit | 1.368 | 0.777 | 1.8x |

This measures **native compilation stages**, not the complete `gandr build`,
browser backend or website. A research-only Goose adapter imports the actual
`packages/cli/gandr.goose` implementation and reuses its native staging,
GSX/native cache keys, output digest checks, input fences and gzip-module
builder. It omits browser compilation, configuration parsing and asset
publication. The original server's unchanged case confirms both GSX and native
cache hits with **zero GCC invocations**. After the edit, its cached runtime,
transport and gzip module survive: only one GCC invocation is needed. This is
not a deliberately uncached original baseline.

The formatter comparison invokes ordinary `goose build`; its runtime object is
cached after the first build, but Goose still compiles/links the program on
subsequent invocations. No outer whole-output cache was invented for that
command. Combined FTLC has a whole-result hit on unchanged input and function
reuse after an edit: 185 reused/six generated for the formatter, 699/60 for the
server. The formatter's unchanged ratio therefore includes a cache-policy
difference, not just backend speed.

Both sides retain Goose's debug/runtime checks and target `-O3
-march=x86-64`. A research GCC wrapper appends those flags and `-g0` after
Goose's default debug flags; its process/logging overhead is included, not
subtracted. No fast-math, LTO or check removal was added. Each sample starts
with private empty tool/output caches; OS caches are not dropped. The processes
use one CPU affinity without claiming CPU isolation. These selected-case
measurements do not establish generated-program runtime performance.

Dependency packaging differs intentionally: the original host uses system
shared libuv, dynamically loaded Brotli and a separately cached Goose gzip
module. FTLC compiles its bundled C source closure into the server. Consequently
this compares the current usable workflows, not two identical C-only link jobs.
Formatter output/help edits and both cold/edited servers' HTTP health and SSR
values 4/6 pass outside timed intervals. All unchanged artifact hashes match;
edited hashes change. The owned 5589 listener stopped; normal tools, the
development website, Git and deployment were unchanged.

Evidence: `/home/toby/dev/ftlc-goose/benchmarks/legacy-workflow/README.md`,
the retained adapter/runner, exact GCC commands, cache results and raw logs under
`runs/20261229T075036.190158Z/`. Its `report.json` SHA-256 is
`b7a9f268fccd5a01ba296bf5a661e4ee159b276c751ef7619079fe0f6c31a60d`.
The server edit improvement is about **43% less wall time**; finer native
dependency/frontend reuse remains a potential follow-up, not an implemented
result of this measurement.

### Incremental contributor bootstrap — passed

This B360 increment makes `ftlc-goose/build_optimized.py` reuse unchanged
compiler objects and links. This is a maintainer-build improvement: changing
the Gandr adapter should not rebuild the FTLC backend. It does not change the
application compiler or select a new production SDK. Inputs include declared
source trees, compiler-discovered user/system headers, flags, compiler identity,
link support archives and output hashes. Candidate objects/executables replace
prior outputs only after successful build and input validation. The first run
establishes receipts; later runs can reuse them. `--force` explicitly rebuilds
all stages. One build lock coordinates bootstrap writers; the existing baseline
objects/binaries remain untouched.

The focused check passes: unchanged builds reuse all **16 stages**, a temporary
driver edit with its original mtime restored rebuilds just the driver object and
Goose executable link (**two built, fourteen reused**), and the backend object's
bytes/mtime remain unchanged. A subsequent invalid edit fails without replacing
the working object or either compiler. Source restoration reproduces the exact
previous qualified compiler hashes. The existing valid/lifetime control and
Gandr check pass; no website, browser, full-suite or new timing campaign ran.
This is contributor bootstrap reuse, not a new application-build speed claim.

Evidence: `/home/toby/dev/ftlc-goose/optimized/qualification-incremental.json`
references `checks/incremental-bootstrap-20261229T081320Z/qualification.json`,
SHA-256 `0267d3b48be01b3033dd7d1264625cc936743a515cbd32562f1d7a88c7ef7ef4`.
The first seeding build and each built/reused/failed stage retain their logs.

The prerequisite source review corrected an earlier possibility: FTLC's current
`-c` object serializes the original source `Unit`, flags, header identities and
symbol summaries. The link path restores and reparses those units; it is not
a reusable parsed-IR/native-object cache. Building native dependencies this
way would therefore not remove the measured parsing work. A deeper frontend
cache and Goose runtime/module splitting remain deferred. Awesome Goose and
Goose Index were consulted again; this increment adapts the existing bootstrap
and compiler dependency machinery rather than introducing a package manager
or another runtime library.

### Checkpoint stabilization

The opt-in static Brotli loader now leaves availability false after rejecting
an unsupported major version, including on repeated calls. A narrow native C
control checks repeated static rejection, static acceptance and the unchanged
dynamic loader against the installed runtime library. Evidence is retained in
`/home/toby/dev/ftlc-goose/optimized/checks/static-codec-stabilization/`.
The previously measured compiler source bundle remains frozen at its recorded
identity; this checkpoint does not rebuild it or revise earlier measurements.
Ordinary dynamic-library builds and installed toolchain selection are unchanged.

### Relocated Gandr adapter (December 31, 2026)

The Gandr-specific FTLC adapter now lives under
`packages/cli/ftlc/gandr/`. It derives its frontend from the canonical
`packages/compiler/gsxc.goose`, bundles the required libuv/Brotli source closure
and Goose gzip module into generated outputs under `build/ftlc/gandr`, and
consumes the generic FTLC core only through an explicit, source-verified
`FTLC_GOOSE_ROOT` core manifest. It does not rebuild or modify the generic
checkout during an adapter build.

The focused relocated proof passed: source-located rejection preserved the
previous native output; the generated native host served SSR and health; gzip,
Brotli and deflate responses round-tripped with the expected headers. This is
one synchronous native profile only. Browser Wasm, all Gandr profiles, SQLite,
auth, full-site qualification and any production toolchain replacement remain
out of scope.


The former `ftlc-goose/extensions/gandr` working directory is archived at
`/home/toby/dev/gandr-research/ftlc-integration-history/dec31-original-extension`.
It retains the original generated frontend/resource files, failed attempts,
packaged qualification and optional SQLite compatibility research. Earlier
absolute paths in historical evidence identify the original location; they
are not current build inputs. The active generic core build no longer reads
that directory, and its Git history is unchanged.

The relocated adapter uses Gandr's existing checked compiler bootstrap for
unchanged-input reuse and atomic executable publication. A changed adapter
input rebuilds the Gandr adapter; the generic Goose/FTLC core remains a
separately verified retained input. This migration does not claim new build
speed measurements or per-module/function caching changes. Updating the old
generic orchestration invalidated its previous receipts and caused one core
rebuild before the independent core-export path was installed.
