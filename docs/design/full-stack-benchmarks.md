# Full-stack benchmark research

Research recorded December 15, 2026 at Toby's request. B252 tracks the follow-up.
No benchmark was installed or run, no results were published, and no separate
repository was created. Existing browser-framework scores remain separate.

## December19 review and repository/publication direction

The user confirms benchmark suites remain independent repositories, each to be
forked under their GitHub account. Keep execution tooling, adapters and full
archives outside Gandr. Gandr stores compact validated publication JSON and
links to exact benchmark commits/manifests after the forks are published.
Actual upstream submissions that include Gandr are deferred until Gandr is live;
preparing or running a local comparison does not authorize submitting a PR now.

Quick priority review: Proa remains first for separate SSR/HTTP/streaming and
startup/memory experiments; hypersig's server-owned TodoMVC is the stronger
second candidate for full-stack interactions. Its inspected Datastar backend
remains Rust/axum, not Go. Laravel's current suite has expanded to seven MySQL
API implementations, but its documented HTTP reproduction requires Laravel
Cloud resources. PetClinic remains a JVM application reference, and
benchmark-datastar a narrow DOM-morphing diagnostic.

Correction to the December15 TechEmpower description below: GitHub currently
marks `TechEmpower/FrameworkBenchmarks` archived/read-only (page checked
December19, displaying March24,2026). Its workloads remain a useful reference,
but do not plan an accepted upstream PR there without first finding an active
successor or confirming maintenance. This lowers its contribution priority.
Source: https://github.com/TechEmpower/FrameworkBenchmarks .

These are research/priority findings, not authorization to implement additional
suite adapters while the ten-entry browser benchmark is active.

## Requested adapter, upstream and publication work

Preferred workflow clarified by Toby: he creates forks of the comparison
projects; we work in separate local checkouts of those forks, pin the upstream
revision and add Gandr's build/run adapter there. First prove correctness and
smoke execution, then collect comparable measurements when the machine is
available. Keep the forks runnable independently of this repository and prepare
upstream contributions from those branches later. This clarification does not
create forks, publish changes or start timing runs.

Toby requests doing the comparisons and obtaining actual numbers, adding Gandr
to suitable existing projects, submitting upstream PRs and publishing the
verified results on our site. This is queued work under B253–B255, not an
assertion that adapters, runs or contributions already exist.

Clone/pin relevant benchmark projects in independent checkouts outside the core
Gandr repository when implementation is picked up. Begin with the streaming/HTTP
suite, add Gandr and missing Go/Node/Bun reference adapters as appropriate, and
then evaluate TechEmpower-compatible backend profiles. Reuse existing Rust
adapters. Confirm contribution rules and accepted workload semantics before
choosing the integration surface. A separate extension/fork remains an option
when upstream does not support the requested profile; disclose that distinction.

First establish parity and reproducible smoke execution, then collect actual
quiet-machine measurements with raw samples/provenance. Submit reviewable,
self-contained adapter/harness PRs to the relevant projects with build/run
instructions, supported scope and correctness evidence. Upstream review can
require changes and acceptance is not assumed. Benchmark claims should identify
whether an adapter is local, PR-submitted or merged.

The same workflow applies to the existing js-framework-benchmark integration:
reconcile our current generated collection renderer with upstream entry and
correctness requirements, contribute a reproducible Gandr implementation, and
obtain a fresh canonical comparison when the machine is available. Preserve
historical results and distinguish the bounded/experimental backend from general
framework coverage. Browser contributions are tracked in B254 and
[the browser benchmark design](framework-benchmark.md).

Publish separate backend HTTP, SSR, streaming and browser benchmark sections,
with per-workload comparisons, resource/size information, method/source/raw-data
links, exact versions and PR status. Show unfavorable results and unsupported
cases as clearly as wins. SSR speed and Go-backend competitiveness are release
engineering goals to measure; no guaranteed parity threshold or score is claimed
before data exists. Site numbers must come from validated artifacts, not copied
headline claims or manually combined runs.

## Findings

There are reusable projects, although this search did not establish a single
widely adopted suite covering Go/Datastar, JavaScript full-stack frameworks,
Rust full-stack frameworks and Laravel across both browser and server behavior.
Project descriptions and source contracts were inspected; their reported
performance was not independently reproduced.

- [Proa Labs framework-benchmarks](https://github.com/Proa-Labs/framework-benchmarks)
  is the strongest candidate foundation for SSR/HTTP/streaming work. Its README
  describes separate render-only, full-framework SSR, HTTP, streaming and cold
  start experiments, pinned inputs and output-parity gates. The renderer roster
  includes Go html/template and Leptos; that does not establish a Go/Datastar
  interactive adapter. It is Apache-2.0 and maintained by the author of one
  competing framework. Audit the actual protocol/adapters before adoption.
- [hypersig bench/compare](https://github.com/imaimai17468/hypersig/tree/main/bench/compare)
  supplies a shared browser harness and behavior specification for a 2,000-item
  server-backed TodoMVC. The inspected [SPEC](https://raw.githubusercontent.com/imaimai17468/hypersig/main/bench/compare/SPEC.md)
  includes Datastar, Next, React, TanStack Start and Nuxt; its Datastar backend is
  Rust/axum, not Go. Mutation requests must reach the server, but optimistic UI
  is permitted. The crate README also advertises Leptos/Dioxus results while the
  inspected harness README/SPEC list seven implementations: pin and reconcile
  the actual revision/roster before relying on coverage. A useful interactive
  starting point, not proof of a current Go/Datastar comparison.
- [Spring PetClinic benchmark](https://github.com/xmlet/spring-petclinic-benchmark)
  compares Java/JVM implementations using Datastar, React and Thymeleaf with
  application-level browser/server tests. Useful architectural reference, but
  not Go/Datastar or a broad language comparison.
- [benchmark-datastar](https://github.com/zachwill/benchmark-datastar)
  compares DOM replacement/morphing on small and large fixtures. It isolates a
  client operation rather than measuring server work or complete applications.
- [TechEmpower FrameworkBenchmarks](https://github.com/TechEmpower/FrameworkBenchmarks)
  is the established backend-oriented reference: JSON, database and template
  workloads. It does not by itself answer interactive browser/SSE performance.
- [Laravel framework benchmarking 2026](https://github.com/laravel/laravel-framework-benchmarking-2026)
  includes Laravel PHP, Laravel Go and Laravel Rust implementations of a small
  MySQL JSON API. It is useful for that comparison family, but its published
  reproduction process is Laravel Cloud-specific and has no interactive UI
  workload. Verify the named versions and actual deployment mode when adapting.

Search also surfaced a StarMaster Go/Datastar versus Bun/Datastar versus Remix
comparison, but its primary article was inaccessible through the research tool.
Retain it as an unverified lead, not a foundation for numerical claims:
https://open-letter-web-devs.stardustdb.com/ .

## Recommended direction

### First priority: backend response streaming

Toby specifically prioritizes backend streaming comparisons against Go, Rust,
Bun and Node. Inspecting the [actual streaming workload](https://github.com/Proa-Labs/framework-benchmarks/blob/main/benchmarks/streaming/README.md)
confirmed production framework streams, deterministic delayed sections,
first-byte/full-response percentiles, CPU/RSS, equal per-core budgets and
load-generator validity checks. Its current streaming adapters are Proa,
Leptos, Marko and React; Go and distinct Node/Bun runtime coverage need adapters
and verification. Declared delays must be separated from scheduler/flush cost.

Start with two separately reported levels:

- **Transport baseline:** Gandr's current native streaming transport versus Go
  net/http, Rust Tokio/Axum and the same minimal application on Node and Bun.
  Send identical bytes with the same sizes and ready-time schedule; include a
  ready-immediately variant, delayed independent/dependent sections, slow readers
  and disconnects. This measures HTTP scheduling/copying/flushing/backpressure,
  not full framework rendering or the performance of Go/Rust in general.
- **Framework rendering:** generated Gandr output versus Go/Datastar with a named
  template engine, Leptos and selected JS streaming renderers. Use equivalent
  page content/readiness and idiomatic output protocols, reporting protocol byte
  overhead. Do not pretend the current bounded Gandr renderer supports arbitrary
  upstream fixtures; begin with a shared supported subset and retain unsupported
  cases explicitly. Transport and framework results must remain separate.

Measure client-observed useful shell, section arrival relative to readiness,
complete-response latency, successful throughput, CPU per response and memory
under increasing concurrent streams. A server write call or received headers
alone is not proof that useful content reached the client. Validate full content,
section ordering/placement, per-request isolation, cancellation and bounded output
before trusting timings. Count all server threads/processes; distinguish per-core
comparisons from multicore scaling. Start uncompressed with matching HTTP and
connection policies, then report compression/proxy variants independently when
supported. These are queued profiles, not measurements or a directive to change
the pinned toolchain. Broader browser CRUD/interaction comparisons come later.

Evaluate adding adapters to an existing suite or maintaining a separately
versioned extension/fork before writing a new harness. Keep comparison code in
a separate project from Gandr's compiler/framework repository; pass a pinned
Gandr distribution/source revision to its adapter. Published benchmark results
must disclose maintenance by a competing framework and permit independent
reproduction. Review reuse licenses/attribution before copying code. Creating
that project is a subsequent step, not performed by this research.

Start with Gandr and Go/Datastar plus Leptos, then add a representative JS
full-stack implementation and Laravel family adapters as the contract permits.
Choose pinned stacks rather than claiming to compare a language in general.
Keep Gandr capability gaps explicit; implement equivalent supported workloads
instead of compensating with a special benchmark-only renderer.

Suggested first profiles:

1. Initial SSR of a shared table/catalog, browser activation and total delivered
   HTML/JS/Wasm bytes, with cold and warm loading separately reported.
2. Server-confirmed add/update/delete and filtered results, including arbitrary
   sparse row updates. Check actual persisted state after reload. Measure local
   feedback separately from authoritative completion and final DOM paint.
3. Independent/dependent async data requests and streamed late sections: time to
   useful shell, individual visible updates and complete response, with scripted
   dependency delays shared across implementations.
4. Many simultaneous users/live streams: response distributions, successful
   throughput, CPU, memory per connection and disconnect/cancellation behavior.

Use the same logical data, validation, authorization work where included,
database queries/indexes, durability requirements and visible outcomes. Allow
idiomatic rendering/transports while reporting different work/bytes. Test local
and simulated network latency; distinguish client-local, optimistic and
server-confirmed operations. INP or an early spinner alone cannot establish
server-confirmed task completion. Keep JSON-only backend kernels, render-only
tests, full HTTP and browser interaction results separate rather than assigning
one overall winner.

Use fixed seeds, production configurations, pinned versions, actual correctness
gates and artifact/source hashes; record cold starts, warmup, resource/worker
limits, compression, caching/preloading and the load generator separately.
Report p50/p95/p99, errors/timeouts, CPU/RSS, network traffic and retained raw
samples. Sustained load and equal-load latency matter alongside capacity.
Precision runs require Toby's quiet-machine confirmation; separate-project
listeners need registered approved ports. Do not launch tests against external
demo sites or mix these results into js-framework-benchmark rankings.

## December19 selected SSR/HTTP evidence

The first B253 increment is now measured in the independent local Proa fork,
`/home/toby/dev/gandr-benchmarks/framework-benchmarks`, branch `gandr`, upstream
`9ba5beb6a1d0dcd51ed4dcec3d9be5048bc8012e`. Scope is one32-card page and
Gandr / Go html/template / React, not the full upstream publication campaign.
The website publishes the paired evidence at `/benchmarks#server-rendering`.

Renderer capture `canonical-ssr-v1-2026-12-19T22-40-57-928Z-193dabab` passes three
independent process rotations, each200 warmups and2,000 timed renders. Median
of process medians: Gandr22.502µs, Go1.27.5 html/template129.6515µs,
React19.2.4/Bun1.4.2 84.138µs. A preliminary system-Go1.22.2 attempt remains
external and is not selected for publication. Go's standard template engine is
one comparator, not a claim about all Go rendering libraries.

Gandr uses actual normal GSX components/signals/props and its generated native
model. The fixture's topology is fixed4×8; dynamic strings remain runtime reads.
Its fresh39,425-byte output retains hydration markers/text wrappers, versus
25,108bytes for Go and25,202bytes for React. Unmodified upstream DOM comparison
rejects those wrappers. The local documented `gandr-hydration-v1` comparison
ignores only numeric node attributes and pure numeric-marked text wrappers;
content, classes and ordinary attributes still match. Eight real browser checks
include strict rejection, runtime variation/escaping and negative controls.
This is local admission, not unchanged-upstream acceptance.

HTTP runs use the same fresh per-request HTML and the unmodified generic Gandr
libuv transport. Go uses net/http, GOMAXPROCS=1; React uses Nodev24.11.0 rather
than the renderer-only Bun process. Three rotated repeats each cover64-client
capacity and a separate2,000rps arrival schedule,1s preroll+5s measurement.
All18 phases pass response hashes, zero-error and generator validity checks.
Median capacity: Gandr5,713.2rps, Go4,588.8rps, React/Node4,721.6rps.
Fixed-rate p50 latency is1.637ms /0.839ms /0.934ms respectively: Gandr does not
win every metric. Its current transport closes each response; the references
retain HTTP connections. B023 already owns general keep-alive/production HTTP
work. Server processes were pinned to logical CPU2; this shared-machine run
makes no CPU-isolation claim. No compression, response cache, database or
streaming workload was measured.

Compact publication `20261219T225134Z-e23fcca6` contains148,177bytes in six JSON
files under `results/server-benchmark/runs/`. Full source archives, native
binaries, private tools and earlier attempts stay in the independent fork.
The exporter rechecks both exact retained source archives and current native
compiler/model/transport artifact hashes. Website publication recomputes displayed
statistics from per-process/per-phase data; invalid/changed evidence is rejected.
Both Chromium and Firefox verify the live browser+SSR+HTTP matrices and exact
raw downloads. GitHub-hosted forks/authentication remain pending; no PR opened.

For the next benchmark discussions: hypersig's server-backed2,000-item ToDo
comparison adds initial-page delivery, client startup and mutation-to-visible
update behavior across the whole stack. See its [published README](https://docs.rs/crate/hypersig/0.8.1).
It is distinct from isolated browser operations and this one-page renderer/HTTP
study. The formerly recorded `hypersigbench/compare` GitHub URL did not resolve
in the December19 check; reconfirm the actual repository/commit before adoption.
TechEmpower adds protocol/JSON serialization and database-query/update/fortune
profiles; its [test requirements](https://github.com/TechEmpower/FrameworkBenchmarks/wiki/Project-Information-Framework-Tests-Overview)
include keep-alive/ORM/pool responsibilities. The upstream repository is archived,
so use it as a separately pinned local methodology/fork rather than promising
an available upstream PR route. Neither additional suite was started here.

## Cloudflare isolate footprint comparison — queued December20

B353 separately records comparing Gandr server Wasm and SolidStart server
JavaScript for a minimal application and a matched ToDo workload on Cloudflare
Workers. Inventory the entire backend deployment and initialization closure,
then qualify observable startup memory; uploaded, compressed and resident bytes
are different quantities. Browser assets and pure SSG delivery remain separate.
The ToDo's deferred persistent backend is not an implicit prerequisite or new
implementation authorization. [The proposal](../roadmap/B353.md) specifies
workload parity, version/build pins, module-loading evidence and compact result
publication. No comparison, new harness or cloud deployment has started.
