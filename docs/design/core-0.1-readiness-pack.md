# 0.1 release-readiness pack

December25. Toby authorized all six finishing pieces after reviewing the
release contents: offline authoring guidance, executable references, profile
matrix, editor setup, compatibility/recovery/reporting and clean-environment
qualification. This is local release preparation, not a new language feature,
final version/channel selection or remote publication.

Subsequent hands-on workflow review found and corrected an installed-launcher
dot-path bug. The [project-root follow-up](sdk-project-root-workflow.md) records
the new `0.1.0-dev.fe676fa1dd61` candidate and actual cwd/watch checks. The
`0.1.0-dev.678d9aecaa02` evidence below remains its original historical receipt;
it did not establish the subsequently failing `gandr build .` case.

## Source and packaging

`docs/sdk/` is the authored compact offline pack. `scripts/package-tool-dist.py`
copies it to SDK `docs/`, adds an SDK-root `AGENTS.md` entry, and ships
`examples/release/` at SDK `examples/`. The existing per-file manifest covers
these files and the compiler/runtime/toolchain closure together. There is no
second language parser, agent-specific syntax or independent documentation
version resolver.

The authoring guide and profile matrix direct users to the actual selected
compiler and stable offline repairs. Collections and stream output retain
their separate profile limits; inclusion in the compiler does not make them
default application scaffolds. The SDK's VERSION and project pins select one
matched unit. Detailed online documentation remains separate from this compact
pack.

The VSIX is a separate qualified release asset, with its own hash; it is not
silently embedded as a second compiler or installed into the user's editor.
The existing adapter tests qualify grammar, formatter and LSP transport, not
every manual VS Code UI/platform combination.

## Qualification

- Offline guide links must resolve within the packaged SDK. The real compiler
  checks the actual canonical GSX fence in the shipped guide.
- Reference examples must execute stated semantic assertions with installed
  tools and without repository runtime fallback. Compile-only, native, Wasm
  execution and browser behavior are recorded separately.
- A disposable Ubuntu 24.04 image starts without a compiler/pkg-config or
  Python/Node. Its recipe installs only documented native/install prerequisites.
  The runtime receives the local release archive and an output directory; the
  checkout and host SDK homes are not mounted. No external network is available
  during install/build/run. The proof exercises doctor/new/check/plan/build,
  filesystem export, native HTTP and exact Wasm delivery on container-local5590.
- Existing relocated Chromium/Firefox and installed-LSP checks remain useful
  independent gates; HTTP delivery in the container is not a browser assertion.

Current local evidence lives under `build/dec25-release/readiness/`. Final
qualification records bind exact archive, SDK manifest, editor and source
identities. The older B082 candidate remains intact as historical evidence.

The Ubuntu container shares the host kernel. It qualifies the recorded distro
and dependencies, not all Linux distributions, clean hardware, Safari/mobile,
signing, production security or cross-version source/data compatibility.

## Distribution and decisions

The compatibility and reporting pages document explicit pins, rebuilds after
schema changes, retained versions and application-level data recovery. They
do not promise automatic migrations or a support SLA. A confidential reporting
channel is GitHub private vulnerability reporting once enabled, as selected by
Toby. Enablement/verification before public publication remains explicit; do not
invent an email address or claim the setting is already enabled. GitHub's
[documentation](https://docs.github.com/en/code-security/how-tos/report-and-fix-vulnerabilities/configure-vulnerability-reporting/configure-for-a-repository)
documents the public-repository and administrator boundary. The root SECURITY.md
and shipped reporting page retain an interim private-contact request path.

Final public version, channel, hosted URLs and publication remain separate.
Do not upload the local `file://` installer unchanged or relabel an existing
immutable development archive. B001/B082/B084 and B085 keep their broader work;
the six-piece bounded pack does not complete every parent item.

## Qualified expanded candidate

The expanded local SDK is `0.1.0-dev.678d9aecaa02`, with 337 manifest-listed
files plus the manifest. Its manifest SHA-256 is
`055de1c1116f369615bc8421493c69acec73f0d7f7bd10ef4584e3adb602191a`;
its archive SHA-256 is
`69304490b37e8ff6dfdc00af0afb6e57ee0dd78215574923ba8d1074c83d27c8`.
The previous candidate's existing payload is byte-identical except VERSION;
28 authored pack/policy/example files are added. No compiler/runtime semantics
or dependency pins changed in this batch.

Passing expanded-candidate checks:

- `offline-proof/report.json`: all compact local links resolve, guide copies
  match their authored sources, the guide's actual GSX fence compiles.
- `examples-final/report.json`: the four shipped Bash runners execute native
  assertions and the same O2 Wasm probes with exact stdout parity. They check
  synchronous queued/memo publication; async failure retention/recovery; typed
  in-process server dispatch; action argument capture/busy/newer-edit/disposal.
  Their O2 delivery clients compile too. No live RPC server/browser execution
  is attributed to these standalone probes.
- `clean-environment-final/report.json`: the exact expected manifest and
  archive install in a digest-pinned Ubuntu 24.04 image, provisioned from the
  documented prerequisites. Both starters check/build, the site exports, and
  native HTTP delivers SSR and the exact Wasm bytes. No checkout mount,
  consumer Python/Node or external runtime network. All four shipped reference
  runners also execute natively and build their O2 outputs inside this container
  using automatic installed-SDK discovery.
- `community-qualified/`: relocated minimal/Unicode/filesystem-site build and
  export; six actual headless Chromium/Firefox interactions; dependency edit
  invalidation and restored SDK hashes.
- `lsp-qualified/report.json`: mixed-site export/warm native reuse and the actual
  installed public LSP initialize/diagnostic/shutdown exchange.
- `editor/qualification.json`: VSIX0.0.12 passes 13 grammar, 18 formatter and
  7 LSP adapter checks and archive inspection. Its separate asset is 20,190
  bytes with SHA-256
  `8349277490c274433b4feebd9742bda74b5ccc2460da7f3bc3993a0ebbc99bc8`.

These paths are relative to `build/dec25-release/readiness/`. That directory's
`qualification.json` binds reports and release assets. The version directory
under `downloads/` has generated release notes, a short qualification summary
and the separate editor asset. All are local preparatory artifacts.

The package checker rejects accidental reuse of a nonempty explicit output
directory, preserving prior candidates. Strict inventory/version/license/byte/
symlink tests pass. Failed early example-driver attempts are retained under
`reference-integration/`; final driver assertions were fixed without changing
the compiler. Original main5575 remains PID620235; owned5589/5590 listeners
stopped. No fresh whole-suite pass, remote publication, installed default
change, manual editor UI matrix or production certification is claimed.

## Ecosystem reuse review

Rechecked [Awesome Goose](https://github.com/carabistouflette/awesome-goose)
and [Goose Index](https://github.com/safdafang/goose-index). This task packages
existing Gandr contracts and runs the existing compiler/editor/SDK workflows;
no new language, scheduler, package resolver or implementation library is
needed. Reuse the existing Goose compiler tools, source-backed fixtures,
manifest/checksum pipeline and editor adapters. No additional library was
selected for adoption on the strength of a directory listing.


December27 source cleanup: the earlier shipped reference-project results below
remain historical. Current SDK delivery tests compile canonical Learning cases
with tests-only probes; `examples/release` and SDK `examples/run.sh` are retired.
The new private candidate passes native/O2 delivery checks; the clean Ubuntu
container was not rerun for this cleanup. See [SDK delivery checks](sdk-delivery-checks.md)
and `build/example-retirement/qualification.json` for the bounded current evidence.
