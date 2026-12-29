# Compiler-embedded guidance cards

December26, 2026. Requested definition under B084/B001; related to the highest
ranked LLM feedback work in B355 and later measurement under B033.

**Status: implemented and qualified bounded first slice, December26.** Toby
authorized implementation. Twelve cards are embedded in the current source compiler, available
through `gandr guide` and `gsxc --guide`. Authored source is `docs/guide/`;
selected diagnostic cards reuse `docs/diagnostics/`. This does not adopt the
other parked Blood language features or complete broader B084 work.

December28 adds `goose-authoring`, generated from the single authored
[Goose/Gandr agent skill](../guide/goose-gandr-authoring/SKILL.md). The repository
AGENTS and installed SDK agent instructions route implementation work to it;
SDK packaging includes the skill file. Ownership, buffer reuse, aggregate layout
and focused diagnostics are source-derived practices, not measured agent gains.

## Evidence and useful pattern

Blood's [guide index](https://github.com/anomalyco/blood/blob/dev/docs/guide/README.md)
describes short cards embedded in its executable, usable offline outside a
project. Its
[topic registry](https://github.com/anomalyco/blood/blob/dev/docs/guide/topics.tsv)
records IDs, titles, summaries and per-topic byte limits. Authored cards generate
[compiler string data](https://github.com/anomalyco/blood/blob/dev/compiler/drive/guide_data.blood),
rather than being loaded from the checkout at runtime. The documented workflow
requires compiling card examples; its
[example source](https://github.com/anomalyco/blood/blob/dev/docs/guide/examples.blood)
also describes a consistency check between examples and card text.

This is a source/documentation inspection of the moving `dev` branch, not a
Blood binary trial or a performance/productivity result. The valuable pattern is
small discoverable answers tied to the installed compiler, with checked examples
and size budgets. Gandr should reuse its existing source-backed documentation
tools rather than copy Blood's code or maintain a second handwritten example
set. The broader comparison remains in [the ranked review](llm-first-release-review.md).

## User and agent contract

The compiler itself must answer without a project, repository, documentation
directory, stdlib checkout, Python, Node or network access. Merely shipping
Markdown alongside the SDK does not meet this requirement. Guide queries must
not run `build.goose`, start a compiler worker, create `build/` or scan a project.

The normal installed CLI may forward to the compiler's provider, as it does for
LSP. There must be one topic registry and one embedded payload, not independently
maintained CLI/compiler implementations. Supported usage:

```text
gandr guide
gandr guide list --json
gandr guide reactivity
gandr guide GANDR-R002
```

The compiler executable implements the early `--guide` entry, so copying that
executable alone still leaves its guidance available. The installed CLI forwards
before reading SDK metadata or probing toolchains.

Default output is a compact starting card plus topic discovery, not the full
manual. A topic returns one complete short card. The JSON index gives stable
IDs, summaries, supported profiles, status, byte sizes and guide-set identity.
An unknown topic exits nonzero and offers the index; it must not silently print
another topic. Plain text is for terminals/LLMs; JSON is for reliable agent
discovery. No pager, ANSI dependence, automatic downloads or full-text search is
needed for the first slice.

## Ranked initial content

| Priority | Card | Immediate value |
| --- | --- | --- |
| 1 | `start` | `build.goose`, SDK pin, project-root commands, check/build/dev loop, generated output and the actual editable entry. |
| 2 | `profiles` | Select the correct existing compiler profile, exact inputs, implemented types/features and exclusions before generating code. |
| 3 | `reactivity` | Canonical signal syntax, source versus derivation, committed reads/queued writes, `untrack`, `latest`, flush and effect boundaries. |
| 4 | `diagnostics` and selected stable code cards | Structured diagnostics, source locations and a checked bad/fixed example for the common GSX/R001/R002 repairs. |
| 5 | `types-and-ownership` | Nominal types, owned text/records, supported bounds and the distinction between Goose memory rules and Gandr task/component ownership. |
| 6 | `async` | Early dispatch, explicit await, continuation/cancellation, stale result rejection and admitted profile limits. |
| 7 | `modules` | Import/package identity, native/browser separation, shared inputs and actionable module/type repairs. |
| 8 | `testing-and-traps` | Which native/Wasm/browser checks establish which claims; common unsupported combinations and concrete alternatives. |

Start with priorities1–4 and only their selected diagnostic codes. Do not turn
the first pass into an embedded copy of every Learn page, extension API, upstream
Goose manual or contributor backlog. Broader signature lookup remains an
independent compiler/LSP design. Each card needs supported syntax, exact command,
profile and current bounds, an actual example, common mistake/repair, and links
for further reading. Links are optional enrichment, not runtime dependencies.

## Single source and generation

Keep authored guidance in the documentation source, with a small typed topic
catalog. Select or refactor the existing SDK guidance and diagnostic guides into
short reusable sections. The complete SDK/site guide and embedded card should
consume those sections; do not copy prose into compiler source by hand.

Use the existing Goose documentation extractor and checked source/context
associations for examples. Include the real snippet/example bytes; do not mirror
code into a separate card-test program that can diverge. Partial examples retain
their declared compilation context, profile and expected rejection code/output.

A Goose contributor generator emits a compiler-only module containing UTF-8
string constants, the topic index and lookup functions. That generated module is
a build output, not another editable source or a snapshot directory in each
example. The browser applications must not inherit this documentation payload.
The normal compiler bootstrap must include its source/catalog/snippet inputs in
cache identities and fail publication on stale generated guidance.

Enforced initial budgets: an index of at most48 lines/6KiB, each initial card
at most8KiB and the initial uncompressed payload at most64KiB. Enforce UTF-8 byte
counts, not character counts. An oversized card fails generation rather than
being truncated or silently split into undocumented output. Record actual
binary-size impact; these are content limits, not performance claims.

## Version authority

Return an embedded guide schema version, guide-set content hash and compiler
build identity. Derive identities from declared source/toolchain inputs before
linking, avoiding a self-referential hash of the completed executable.

SDK release identity and compiler build identity are different. Gandr's current
SDK release version is assigned by the packager and supplied to the CLI through
the launcher; the compiler executable does not currently contain that SDK label.
Do not claim that reading an environment variable proves which compiler is
running. A standalone compiler must report its own embedded identity. A managed
SDK can additionally report its manifest-verified release and mapping to that
compiler. Define this association before promising an embedded SDK version.

Profile support must be explicit per card and agree with the compiler contract.
Planned capabilities must never appear as working authoring instructions.
Diagnostic `help` metadata may refer to the applicable card ID alongside the
existing offline file/URL; it should not duplicate repair rules in another table.

## Qualification checks

1. Copy only the built compiler executable into an unrelated temporary directory.
   With project/docs/toolchain files unavailable and an empty tool PATH, index,
   topic and JSON queries still work. No network, source scan or filesystem
   writes are needed; normal compilation still uses its documented inputs.
2. Exercise the installed CLI both inside a pinned project and outside a project.
   Confirm the selected compiler identity and embedded text; no mutable checkout
   documentation is read. Invalid topics/flags produce deterministic nonzero
   errors without build output.
3. Check unique stable IDs, UTF-8, size limits, valid JSON/schema and generated
   freshness. A changed source section or snippet must invalidate the guide build.
4. Compile/run/reject the actual initial card examples with the declared profile
   and source context. For repairs, assert the original stable diagnostic and
   successful correction. Reuse gsdoc and existing runtime tests where applicable.
5. Compare embedded card bytes with their generated SDK/site equivalents and
   verify matching guide/compiler identities across relocations and SDK pins.
6. Record payload/binary sizes and bounded smoke timings. Do not call this proof
   of increased LLM productivity; compare real repair tasks separately under B033.

## Reuse decision and scope

Awesome Goose and Goose Index were consulted; no compatible ready-made GSX
guidance provider was identified. Reuse the existing pinned Apache-2.0 argument
parser, native compiler entry, documentation extractor, diagnostic registry and
JSON/hash utilities. No additional runtime, package manager or upstream language
feature is required. B084 remains partial. The initial seven cards passed actual
compiler-alone filesystem/network isolation, two-file SDK relocation, nine
source-backed native/Wasm compile/reject examples, generation guards and
bootstrap/documentation regressions. Private SDK `0.1.0-dev.e04aac51f80e` is
installed in the sibling starter, with the previous SDK retained and the global
default unchanged. Evidence: `build/dec26-release/compiler-guides/`. Topics5–8,
broader API lookup and measured agent productivity remain follow-up work.

December26: unknown topics now list available topic IDs in the existing text/
JSON `unknown-topic` message, allowing an agent to recover without guessing.
Exact matching, card identities and the error envelope are unchanged; the
existing offline compiler-card test covers the list.

The later December26 source catalog registers existing GSX002, GANDR-R003,
GANDR-M023 and GANDR-M024 repair pages for offline lookup by code. The same
Markdown is reused; no prose copy or new runtime is added. The existing offline
card check passes all eleven topics. Previous SDK snapshots retain their own
recorded catalog until the next delivery batch.
