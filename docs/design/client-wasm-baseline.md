# Client Wasm size baseline — December 18, 2026

With Goose-to-Wasm **v2026.6-10**, the forced empty Gandr client is **16570 bytes**
and a minimal counter is **20824 bytes**. These are not irreducible runtime
floors: the unused float-parsing table is still retained. The original v2026.5-2
measurements below remain historical evidence.

## Toolchain upgrade verification

Native Goose v2026.6 and Goose-to-Wasm v2026.6-10 were installed alongside the
previous versions after checking their release asset SHA-256 digests. Evidence
is under build/toolchain-upgrade-dec18; the original build/client-baseline-dec18
evidence was preserved. The five vendored browser host modules now match the
new Wasm release, with license, commit, archive digest and source hashes pinned.

| Probe | Old raw | New raw | New gzip9 | New Brotli11 |
| --- | ---: | ---: | ---: | ---: |
| Empty Goose | 1014 | 284 | 200 | 174 |
| Unused std import | 12334 | 12123 | 11569 | 11447 |
| Forced empty Gandr client | 16915 | 16570 | 13860 | 13092 |
| Minimal counter | 21156 | 20824 | 15788 | 14391 |
| Writable text | 28762 | 28149 | 18762 | 16299 |
| Constant-argument async example | 97999 | 114213 | 46505 | 36693 |

U001 still reproduces: unused std retains the same four arrays totaling11704
data bytes, including the exact11136-byte float table. The native v2026.6
optimized executable still omits the complete unused table. All13new Goose/
Gandr artifacts execute, including native-image resumption and events. The Go
comparison was not rerun for this upgrade.

The async example grew16214raw bytes (about16.5%); its code-section payload
grew16221bytes while data bytes and source-function count stayed unchanged.
The generated client/model/owner sources match the old probes byte for byte.
This is a compiler-output size regression to investigate under B029, not an
increase in the framework's authored runtime or a measured speed regression.

## Research workspace

Standalone probes, fixtures, upstream checkouts and generated measurements live
outside this repository in `/home/toby/dev/gandr-research/`. The reproduction
instructions are in `wasm-size/README.md`; the measurement script and functional
execution harness are `wasm-size/scripts/measure-client-baseline.py` and
`wasm-size/tests/client_baseline.mjs`. Set `GANDR_ROOT` to the Gandr checkout and
use a private output directory inside that research workspace. Compiler roots
remain selectable with `GANDR_CLIENT_BASELINE_WASM` and
`GANDR_CLIENT_BASELINE_NATIVE`.

Historical paths below describe original runs. `gandr-research/relocation.json`
maps moved paths without rewriting original logs or evidence. The initial
`build/client-baseline-dec18` is now `wasm-size/historical/client-baseline-dec18`;
private upstream-fix measurements are under `wasm-size/`, and the source checkout
is `goose-to-wasm/`. Toolchain-upgrade/site qualification remains in Gandr.

## Original baseline

These are size probes, not performance scores or equivalent full applications.
Normal noninteractive Gandr routes do not download the forced empty/static client.
No production compiler or artifact was optimized by this investigation.

## Reproduction and scope

The original scripts generated source, commands, stdout/stderr, generated
modules, section/data hashes, report.json and validation.json are retained under
build/client-baseline-dec18. Earlier failed harness attempts remain separately.
Neither script starts a server or writes results/.

Goose-to-Wasm v2026.5-2, wasm32 direct backend, -O2,
--wasm-max-pages256. Exact tool hashes and commands are in the report. Compression
is gzip9 with mtime0 and existing system libbrotlienc, quality11/window22/generic.
No Binaryen/minifier was used. Native state images are produced using upstream
Goose v2026.5. Client modules are instantiated and executed using actual host
imports; generated clients restore real native state. Counter/text events and
completed async resumption/no-refetch plus explicit refresh are exercised.
Thirteen Goose/Gandr artifacts and six local Go artifacts execute successfully.
This is not a browser UI/full-suite proof.

## Measured artifact bytes

| Probe | Raw | gzip9 | Brotli11 |
| --- | ---: | ---: | ---: |
| Empty Goose program, normal emitted output | 1014 | 571 | 475 |
| Scalar Goose counter, no formatting/DOM | 574 | 415 | 388 |
| Goose DOM literal through a host import | 571 | 428 | 390 |
| Empty program with unused std import | 12334 | 11748 | 11628 |
| Goose integer formatting + DOM counter | 15021 | 13220 | 12710 |
| Forced empty Gandr client | 16915 | 14108 | 13281 |
| Forced static Hello Gandr client | 16919 | 14108 | 13291 |
| Minimal Gandr integer counter | 21156 | 16044 | 14549 |
| Minimal writable-text Gandr component | 28762 | 19039 | 16561 |
| Actual constant-argument async example | 97999 | 40334 | 33048 |

The empty Goose module includes749bytes of optional name/goose.direct metadata,
which explains why it is larger than the scalar/literal examples. A diagnostic
custom-section-only strip yields265raw/198gzip/177Brotli bytes and executes.
This is not the default output or a universal minimum Wasm program.

The default generated client keeps state validation/restoration, event dispatch,
staged writes, commits, publication/effect plumbing and host interfaces. Async
additionally includes the selected task/frame/owner/cancellation/codec machinery;
that example is not the minimum possible async program. Feature deltas are not
additive accounting, nor evidence that all users pay for every framework feature.

## The retained floating-point table

An unused `import std;` retains four constant arrays totaling11704bytes. The
largest, float_text::POW10_128, is1392u64 entries/11136bytes. Exact serialized-table
hash matches prove its identity. It is precomputed data used by decimal float
parsing; an empty component does not require that parser. Numeric tables also
compress poorly: this one is10870gzip/10795Brotli bytes.

The empty Gandr module has4399bytes in the code section and11956bytes in the
data section, plus other Wasm sections/header. In private generated copies,
removing only unused std imports yields5017raw/2377gzip/1984Brotli bytes, with
the same22 source functions and valid state resumption. This is a controlled
diagnostic, not a supported no-stdlib compiler mode or a general import-removal
fix. The normal compiler still emits the original modules.

The available direct-emitter source filters functions by reachability but
collects/initializes globals without the same filter. That is consistent with
the observed dead-data retention; exact source/binary provenance limitations
and the proposed pure-constant reachability fix are tracked as U001 in
[upstream follow-ups](upstream-followups.md). Preserve used constants, addresses,
compile-time values and observable global initialization.

## Native Goose and the downstream C compiler

Upstream Goose documents its own reachable-specialization pruning, constant
propagation and branch folding before emitting C. It also performs a final
reachability pass after inlining. Native builds then receive further C compiler
optimization. [Goose optimizer implementation](https://aardappel.github.io/goose/docs/implementation.html#4-the-optimizer).

The actual pinned native audit confirms both layers: an uncalled marker function
is absent from emitted C; the unused float table is declared as static const in
the C but its complete11136byte sequence is absent from the optimized executable.
The direct-Wasm path bypasses that C compiler. Do not generalize this single
native audit into a complete unused-data guarantee for every program/backend.
Inputs are retained externally in `gandr-research/wasm-size/fixtures/unused-stdlib`; generated audit
files and observations are under the measurement's native-audit directory.

## JavaScript and memory are separate costs

The currently authored, unminified synchronous bridge's static module closure
is35132raw/10634gzip/9393Brotli bytes. Adding the conditionally loaded task bridge
and clock yields41937raw/13456gzip/11860Brotli bytes. These are per-file compression
sums, excluding HTML/state/CSS and unrelated website scripts. They are additional
to Wasm, and no claim is made that the local host serves these encodings today.

Probe images: empty24bytes, counter32bytes, text288bytes, async48bytes; base64
transport and HTML framing add bytes. Linear memory capacity is not transmitted
as part of the Wasm file: these modules start with1MiB capacity, and the exercised
counter/async probes grow it. validation.json distinguishes instantiated, started
and after-exercise capacities; it does not measure resident memory or establish
a leak. Memory/allocation follow-up remains separate from download size.

## Go and TinyGo comparison

### Current isolated comparison — December18

TinyGo0.45.0, using Go1.27.5 and LLVM22.1.4, was measured in the external
research workspace. Standard Go1.27.5 was measured against identical sources.
All nine resulting modules execute with their matching runtime JavaScript;
empty output and Hello output are asserted. These are size baselines, not
interactive-framework or performance comparisons.

| Browser-target probe | Raw | gzip9 | Brotli11 |
| --- | ---: | ---: | ---: |
| TinyGo empty, normal scheduler | 24094 | 8876 | 7686 |
| TinyGo empty, scheduling disabled | 9920 | 4895 | 4441 |
| TinyGo builtin Hello, normal scheduler | 24230 | 8873 | 7650 |
| TinyGo fmt Hello, normal scheduler | 171044 | 69602 | 57756 |
| TinyGo fmt Hello, scheduling disabled | 25842 | 13421 | 11657 |
| Standard Go empty, stripped | 1855822 | 546772 | 422853 |
| Standard Go fmt Hello, stripped | 2454263 | 707948 | 540799 |

TinyGo flags: `-target wasm -no-debug -opt=z`; the restricted profile additionally
sets `-scheduler=none`. The normal target retains its precise GC and asyncify
scheduler. Standard Go uses GOOS=js/GOARCH=wasm, trimpath and stripped symbols.
Scheduling-disabled results are not general-purpose application defaults.
Additional runtime JS: TinyGo18014raw/5000gzip/4378Brotli bytes;
standard Go16992raw/4352gzip/3752Brotli bytes. Reproduction, exact artifact hashes,
commands and outputs: `/home/toby/dev/gandr-research/wasm-size/tinygo/`.
See [TinyGo release](https://github.com/tinygo-org/tinygo/releases/tag/v0.45.0),
[TinyGo browser target](https://tinygo.org/docs/guides/webassembly/wasm/) and
[Go browser Wasm](https://go.dev/wiki/WebAssembly).

The privately patched Goose-to-Wasm comparison produces4712raw/2182gzip/
1824Brotli bytes for the forced empty Gandr client and8946raw/3870gzip/3065Brotli
for the counter. The counter includes reactive UI behavior absent from the
empty Go programs. These figures do not represent the installed v2026.6-10 SDK,
which has not adopted the patch; its current figures remain at the top.

### Historical standard Go1.22.2 measurement

The installed standard compiler is **Go1.22.2**, targeting GOOS=js/GOARCH=wasm.
No network/toolchain update was performed. Its actual artifacts execute using
the matching wasm_exec.js. Stripped builds use -trimpath and -ldflags='-s -w'.

| Local standard Go probe | Raw | gzip9 | Brotli11 |
| --- | ---: | ---: | ---: |
| Empty main | 1484437 | 437571 | 336290 |
| Empty main, stripped | 1454489 | 428093 | 331710 |
| fmt.Println Hello | 2136795 | 622542 | 474685 |
| fmt.Println Hello, stripped | 2095470 | 609063 | 468867 |

Matching JavaScript support is16687raw/4264gzip/3683Brotli bytes, additional to
Wasm. These are local versioned measurements, not the newest Go, a mathematical
minimum, framework functionality parity, or an application speed comparison.

The [official Go Wasm wiki](https://go.dev/wiki/WebAssembly#reducing-the-size-of-wasm-files)
also discusses a roughly2MB baseline and compression, and names TinyGo as an
alternative. Its very small historical TinyGo example lacks a matched modern
build profile, so it is not placed in our measurement table. Current
[TinyGo size guidance](https://tinygo.org/docs/guides/optimizing-binaries/) describes
size-oriented optimization, removing debug data and avoiding heavy imports such
as fmt. TinyGo uses its own compiler/runtime and has compatibility differences;
it is not evidence that standard Go has the same small floor. TinyGo was not
installed or measured here.

Follow-up priorities: B029/U001 unused-constant reachability and additional
async payload/runtime specialization; B246 memory/frame auditing; B018/B029
route grouping measurements. No toolchain patch is authorized by this report.
