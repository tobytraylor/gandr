# Slipstream layered workspace trial

December28, 2026. Completed **01:18:15–02:19:12 UTC on December29**
(6:18–7:19 PM Mountain on December28), a development window of 60 minutes
57 seconds.
All eight local attempts closed afterward; the controller and owned engine
stopped, and ports 5391/5589 were released. No production deployment or protected
source-acceptance receipt is claimed.

## Work delivered

Two actual agents edited private filesystem layers over the same immutable
application baseline. A later assignment used the combined source as its new
baseline. There were no worker Git commits, branches, rebases or pushes.

The canonical `examples/apps/filesystem-site` keeps seven routes, now with:

- A parent-owned signal and derived value passed to readonly children, with
  compile-time typed callback controls.
- Independent keyed row counts: reorder and same-key seed edits retain local
  state; removing and reinserting a key creates a fresh lifetime.
- Shared navigation, semantic action groups, responsive styling and a concise
  walkthrough. The two counter pages teach different concepts.

The exact combined candidate passed native/Wasm build and static export, then
a Chromium trace covering all seven URLs, controls, readonly props, live seed
updates, keyed DOM/state retention, fresh reinsertion and a 390-pixel viewport.
Final source capture found no authored-source changes from those checks.
Coordinator integration checked every canonical input's expected-before hash.
An original worker still read its original counter after canonical integration.
These are application improvements, not completion of B007/B010's wider scope.

## Observed costs and cache behavior

The starting app had **14 files / 4,565 UTF-8 bytes**, including trial-only agent
instructions. The final snapshot has **14 files / 9,695 bytes**; those trial
instructions were not installed into the canonical app. The read-only SDK was
the existing `0.1.0-dev.af2e255fa1de` package, not a newly rebuilt compiler SDK.

Observed CLI subprocess times, including local authority/namespace work:

| Operation | Observed cost |
| --- | ---: |
| Create a worker, median of eight views | 289 ms |
| Capture, median of twelve successful calls | 392 ms |
| Combine, median of four calls | 249 ms |
| First warm-worker build | 2,375 ms |
| Later unchanged build in that worker | 812 ms |

The unchanged build reused all seven routes and preserved native/Wasm bytes,
sizes and mtimes. Two compiler caches were frozen once: about 1.59 MB of Goose
cache and 130 bytes of route metadata. Workers shared their immutable lowers;
build/export outputs and writable cache uppers stayed private.

Changed-route captures read one changed file, initially 846 or 1,530 bytes.
The final clean integration capture read no source-file content. These are
disk-I/O observations, not proof of constant-time proposal creation.
There was no matched Git/worktree control or quiet-machine comparison. CLI
times exclude model, approval and outer tool-transport latency; no general
speedup or measured agent-productivity claim follows.

## Important limits and next tooling

1. **Full compiler input is unsupported.** The protocol allows up to 200 files,
   200 normalized directories and 128 KiB total. Tracked compiler Goose files
   alone total 1,256,504 bytes across 37 files; `lower.goose` alone is 228,023
   bytes. This excludes other required inputs. Increasing a constant would not
   qualify that closure.
2. **Sharing is per baseline root.** Workers share one materialized baseline,
   but a new distinct root currently writes all of its source files once.
   Worker creation still normalizes and hashes the full source manifest and
   compares its full digest; physical sharing does not remove that memory work.
   Capture reads upper changes, while proposal creation separately normalizes,
   compares, hashes and serializes complete baseline/output data in memory.
   A scalable indexed/root-and-delta path remains necessary.
3. **Agent tools need a structured bridge.** Manual shell/Python transport
   caused quoting/newline mistakes. Manual operation/request labels also caused
   invocation and collision errors. Structured read/write/patch operations and
   client-managed original request IDs could remove those hazards while
   retaining expected-before checks, lease checks and unknown-outcome readback.
4. **Do not inherit complete output trees yet.** Only selected caches were
   tested. Lower-backed directory rename/EXDEV, idle refresh, large repositories,
   crash recovery and hostile-code isolation were not qualified here.

Agent/coordinator syntax and path mistakes were not filesystem defects. In
particular, ordinary `fn()` component parameters were mistaken for supported
compile-time callback parameters; the canonical `<onChange: fn()>` form worked.
The [B084 follow-up](../roadmap/B084.md) records a targeted repair hint.

## Provenance and authority

Checkpoint before the trial: `cd0645f1249843c614c9eb235271d7a76e246183`.
Final source root:
`f67c177f2eb1457c74e3eef98f5c64564ba6eb8e1eb36399989c1a6bf50d70e7`.
SDK manifest SHA-256:
`5d3a6d35c51f89a4820a7e1733dc1458e9c4ae2c39f543efcbc8255dc471e4d8`.
Pinned local-issuer inspection archive SHA-256:
`fdd6d668bd91890584ebac3304aef00e4fbd50a7d7a2b45567dc11c4bcdba3c0`.

The missing local adapter was implemented by the Slipstream thread after Toby's
explicit approval. It used a persisted local Unix-directory profile, actual
engine attempts/fences/workspaces, 300s leases and controller renewal. It did not
mint signed tenant credentials. Development checks are not protected verifier
receipts or source-service acceptance.

Raw tool timings, original outcomes, proposals, hashes, browser scripts and
agent feedback are under `/tmp/gandr-layer-hour/`; compact retained evidence
is also under `/home/toby/dev/gandr-research/layered-trial-20261228/`, with a
file-hash manifest. All 364 SDK files and the pinned issuer payload were checked
unchanged at the end of SDK use; canonical app files match the final candidate.
Feedback was sent to the Slipstream thread and recorded in its
`docs/gandr-local-trial.md`. Runtime tooling stayed pinned during the trial.
At trial close, the changes were uncommitted after the initial checkpoint;
the trial performed no push, website/SDK rebuild or deployment for publication.
The later December29 stabilization checkpoint publishes the application changes
and findings independently, without repeating the trial or website build.

[Workspace direction](agent-workspaces.md), [B322](../roadmap/B322.md).
