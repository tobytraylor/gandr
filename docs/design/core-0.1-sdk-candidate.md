# Frozen 0.1 SDK candidate — December25

B082/B085 bounded qualification following the [0.1 cut-line review](core-0.1-release-review.md).
Toby authorized this gate. This is a private content-derived development
candidate, not a newly published release or an approved general platform matrix.

## Candidate identity

- Version: `0.1.0-dev.70e09f1d7a6b`.
- Bundle: `build/dec25-release/B082/sdk-candidate`, 309 manifest-listed files plus the manifest.
- Manifest SHA-256: `583279771fcd8845ed831337f398f29e88f618d1308a0904a04a91236dfcceea`.
- Pinned tools: native Goose v2026.6 and Goose-to-Wasm v2026.6-10.
- Exact local archive, checksum metadata and installer: `build/dec25-release/B082/downloads/`.
- Qualification index: `build/dec25-release/B082/qualification.json`.

The package operation recorded 396 source inputs unchanged during assembly.
The shipped compiler/CLI binaries, compiler/runtime sources, bridges, repair
guides and templates were checked against the current build/source inputs.
Original, relocated and exactly installed bundles pass the manifest checker.
No installed default SDK, project pin, existing release asset or remote channel
was replaced. Tests use owned temporary/build directories and private SDK homes.

## Passing evidence

- **Artifact inventory:** every listed file hash/length, the complete file set, VERSION/manifest agreement, component-license entries and absence of symlinks. Negative fixtures reject unlisted/missing files, inconsistent versions/licenses, corrupted bytes and a byte-identical symlink substitution.
- **Installed repair guides:** the five original component/reactive diagnostics resolve their help paths inside this exact installed SDK, retain source locations, reject the actual shipped bad fences and compile/run the corrected fences natively. Other shipped guide files are hash-checked; this is not an all-guide execution claim.
- **Exact archive installation:** install the unchanged content-derived candidate from a local file distribution into an outside-checkout private home; verify all installed hashes and run version, doctor, new, check and plan with Python/Node absent from the consumer PATH.
- **Version management:** the existing local HTTP installer proof uses two explicitly synthetic version labels over this candidate's contents. Project selection, cross-project dispatch, update, explicit upgrade/rollback, failed-update retention and checksum rejection pass. This proves the mechanism, not compatibility between independently built historical SDKs.
- **Relocated consumer projects:** minimal and filesystem-site new/check/build/export, warm reuse and invalidation after a vendored dependency edit/restoration pass outside the checkout. The relocated bundle is rechecked after restoration.
- **Actual browser behavior:** minimal counter, Unicode replacement and routed-site controls pass in Chromium and Firefox through the candidate's public dev command on owned 5590. Six project/engine observations record actual browser versions and page errors.
- **Mixed rendering and editor:** the relocated filesystem-site fixture passes selected static export, server fallback and native warm reuse. The public installed LSP exchanges initialize, an unsaved-source diagnostic with GSX001/offline help, shutdown and exit with UTF-16 capability reporting.
- **Async runtime closure:** constants, text helpers, keyboard and submit profiles compile/run natively and as O2 Wasm using the selected relocated SDK. Generated imports do not fall back to repository runtime paths; native/Wasm output agrees. Consumer build commands run without Python/Node on PATH; Node is contributor-side Wasm verification.
- **Fixed-state safety:** the candidate compiler, native/Wasm tools and SDK browser bridge check native-produced enum/text images, valid resumption and rejection of malformed enum, invalid UTF-8, truncated, schema-mismatched, empty and oversized frames before activation side effects. The separate bridge check verifies candidate manifest/Wasm identity. Source-checkout defaults also pass through `npm test -- --state-frames-only`.

No new language, runtime ABI, scheduler or authoring syntax was added. Contributor
test adapters now accept isolated SDK/output paths; existing default paths remain.
The framed-state and SDK-manifest checks are registered in the normal test runner.

## Observed host, not a universal support claim

The recorded host is Linux x86_64, glibc 2.39, GCC 13.3.0 and libuv 1.48.0.
Headless Chromium `148.0.7778.96` and Firefox `150.0.2` pass the selected browser
proof. This does not qualify other Linux distributions, compilers, WebKit,
Windows/macOS or real mobile devices. Required native development packages were
already installed; no clean-machine dependency provisioning was performed.

The minimal application does not acquire SQLite merely because the website or
an optional extension uses it. Browser/Node/Python verification tooling remains
separate from consumer requirements. The bundle includes diagnostic repair
guides; a complete offline Learn/Reference tree remains a parked review topic.

## Failures retained and resolved

The first ordinary-sandbox filesystem-site run could not connect to its resident
compiler. With local IPC permitted, check/build/export passed. That is an
environment restriction, not evidence that the first attempt passed.

The older LSP fixture sent shutdown/EOF together with didOpen, allowing analysis
to be cancelled before its expected diagnostic. The corrected fixture behaves
like a live editor, awaits the diagnostic before shutdown, retains transcripts
and keeps the same GSX001 assertion. No compiler timeout was increased and no
diagnostic expectation was weakened. The first SDK-mode frame-producer attempt
also exposed a missing isolated Goose cache path in the test adapter; the final
adapter uses a private cache. Failed logs/artifacts remain under the B082 output.

Automatic permission review initially timed out on the local installer test;
the permitted retry ran and passed. There is no unresolved approval block.

## Remaining decisions and next work

The bounded candidate gate is qualified. B082/B085 and the wider B355 review
are not declared complete. The next proposed step is B085's final local
release metadata/compatibility/known-limits review: select the next immutable
release version/channel, agree the support statement, assemble the exact artifact
index and document migration/rollback and reporting expectations.

The archive is checksum-verified but unsigned. No fresh full-suite pass,
comprehensive safety/security audit, public production readiness, cross-version
compatibility guarantee or remote Git/SDK publication is claimed. Public asset
hosting, visibility and distribution approvals remain separate. Main5575 stayed
on its existing project-owned listener; owned 5589/5590 proof listeners stopped.
