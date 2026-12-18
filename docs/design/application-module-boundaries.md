# Application module boundaries (B099 working contract)

Current implementation is the conservative subset in
[application-modules.md](application-modules.md): local source helpers with
selected signatures, std as the only transitive Goose import, and explicit
rejection of native sidecars, extern declarations and selected compile-time
capabilities. Native/Wasm compilation supplies further target validation.
The broader closure classification and trusted capability manifest below remain
proposals, not implemented security or purity guarantees. Source imports are
trusted build inputs; this checker is not a sandbox for hostile code.

This is the boundary proposal for reusable Goose helpers, types and generated
GSX support. It is intentionally narrower than a general server-import API.
The compiler must decide the target closure before lowering a page; a browser
module must not acquire native/C/OS capability merely because an imported
helper later calls it.

## What Goose already supplies

The pinned Goose package model gives us useful dependency facts:

* the root declares package sources and refs; package requirements are checked
  transitively and the resolved package is flat and single-version;
* `goose check` typechecks imported Goose files, and package sidecars describe
  native pieces such as `c_sources`, `cmake_target`, `c_libs`, `dylibs` and
  `main_thread_only`;
* the compiler can therefore provide a resolved source/package graph and a
  native-build manifest.

Those facts do not prove target portability. Goose has no target-visibility or
capability-purity field in the pinned package metadata, and `goose check` does
not reject a transitive native/OS edge. The browser standard-library tree also
contains `extern` declarations (including an `os` module), so checking names
such as `os` or `extern` is only a heuristic and is not an acceptable safety
boundary. `goose --stats` and `--specs` expose compilation observations, not a
machine-readable capability manifest that Gandr can safely treat as proof.

## Initial supported contract

The entrypoint establishes context; ordinary imports do not introduce a
second application-wide target annotation in this slice:

* shared GSX imports use **shared context** by default. They may contain
  ordinary Goose declarations, records/types and helpers that are valid in
  native and browser/Wasm builds;
* the existing server/support inputs (`--support`, server-function inputs and
  native hosts) use **native context**. They may import shared helpers and
  explicitly native server capabilities;
* browser-only bindings remain an explicit bridge capability supplied by the
  generated browser ABI. They are not silently available to ordinary Goose
  helpers.

The compiler walks the actual transitive import closure from the selected
entrypoint. A shared closure may not cross into a native package, C/FFI
capability or OS/embed capability. A native closure may import shared helpers.
Cross-context failures identify the importing file, imported module and first
resolved dependency edge. No new required per-module target metadata API is
needed for this bounded slice.

Every resolved module contributes a manifest record containing its canonical
source identity/hash, inherited entrypoint context, direct imports,
package/ref identity, observed sidecar/FFI capability facts and the selected
SDK baseline. The compiler computes the transitive closure and emits separate
native/browser dependency fingerprints. A changed module, package/ref,
sidecar or SDK input invalidates every dependent target; unrelated target
closures remain reusable.

The trusted SDK baseline is pinned to the exact Goose/native and
Goose-to-Wasm distributions used by the build. Its source roots and compiler
versions are already inputs to the existing build manifests. A closure checker
may derive module identities and declarations from those pinned roots, but it
must not call an arbitrary local SDK or silently broaden the baseline. The
baseline is policy data for the compiler/toolchain, not an application-facing
module annotation API. Until Goose supplies an upstream capability manifest,
Gandr should generate a versioned trusted-SDK manifest from the pinned roots
and review it as toolchain input. It is included in target fingerprints and
changed SDK bytes invalidate the affected target.

## Capability rules

The following are hard errors in a shared/browser closure:

* any module/package sidecar with C sources, CMake/native libraries, dynamic
  libraries or `main_thread_only` requirements;
* user/package `extern fn`/`extern "library"` declarations and OS/process,
  filesystem, environment, socket, clock, random-device or native thread
  capability imports, unless the exact declaration is part of the pinned
  trusted Wasm SDK or the generated browser bridge ABI;
* server-only request context, database, authentication or secret access;
* a dependency whose source/package/ref is absent, contradictory, unresolved or
  not present in the root resolution/manifest. Missing optional capability
  annotations are not a reason to guess safety; source and sidecar inspection
  must fail closed when the target cannot be established.

An `extern` declaration is not automatically unsafe in every target: the
pinned SDK itself contains compiler/runtime-supported declarations. The
checker therefore compares the resolved source and declaration against the
trusted target SDK/bridge inputs, rather than treating a symbol prefix or a
small name allowlist as proof. User/package declarations remain rejected in a
shared closure until a real bridge capability contract exists.

Generated i18n catalogs are an ordinary `shared` Goose module. Their generator
and catalog files are build-time inputs; the generated runtime module must not
import the generator, filesystem or locale-loading process. The same rule
applies to future search/schema helpers.

## Deliberately unsupported for this slice

This contract does not add dynamic runtime imports, a second package resolver,
automatic server-call tunneling, arbitrary C adapters in shared code, or a
whole-program proof that an opaque native library is memory-safe. It also does
not infer target classes from directory names, function names, comments or
whether a function happens to be unused. Unused unsafe transitive imports are
still rejected: the target closure is a module boundary, not a call-graph
reachability guess.

## Verification plan

The focused module checks should use small temporary source trees and the
pinned Goose compiler, writing only under `build/`:

1. A shared helper imported by a GSX page compiles for native and browser
   targets; changing its bytes changes both target fingerprints.
2. A shared module importing a server module fails and reports the first edge;
   the same server module is accepted by the native-only entry.
3. A transitive server edge through two shared-looking helpers fails; no
   direct-import-only scan is sufficient.
4. A package with C/CMake/dylib sidecar metadata fails in a browser closure,
   including when the C package is only a transitive dependency.
5. An unclassified user extern is rejected; a declaration present in the
   pinned Wasm SDK or generated bridge ABI is accepted only after its exact
   source/ABI input is matched.
6. Missing, duplicate, conflicting and changed metadata produce deterministic
   diagnostics and invalidate the affected dependent target only.
7. A generated i18n helper and a normal portable helper compile in both
   targets; the generator itself is rejected if accidentally imported at
   runtime.

The checks must compare the compiler's resolved graph and trusted SDK
manifest, not merely grep source text. A negative test that passes only because
a forbidden helper is unused is invalid. The checker must also inspect package
sidecars transitively; a `.build` with C/CMake/link metadata is forbidden in a
shared closure even when no exported function currently calls it. Broader
package registries, lockfile transport, capability adapters and editor
diagnostics remain separate work.
