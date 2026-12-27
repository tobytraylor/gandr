# Compatibility, upgrades and recovery

## Initial qualification boundary

This is an early Linux x86_64 SDK. The recorded candidate host is Ubuntu-family
Linux with glibc 2.39, GCC 13.3.0 and libuv 1.48.0. Qualification includes
headless Chromium 148.0.7778.96 and Firefox 150.0.2. A disposable Ubuntu 24.04
qualification record accompanies the release-readiness evidence when passing.
Consult the artifact's qualification summary for the actual tested image and
package versions; this document is not a promise about every Linux distribution
or minimum libc. Windows, macOS, Safari/WebKit and real mobile devices are not
qualified by these observations.

Consumer builds require Bash, a C compiler and assembler/linker, `pkg-config`
and libuv development files. Installation also uses curl, tar and sha256sum.
On Ubuntu 24.04 the clean-environment recipe installs `build-essential`,
`pkg-config`, `libuv1-dev`, `curl` and `ca-certificates`. Node/Python are
contributor test tools, not normal consumer requirements. Optional extensions
can add dependencies. SQLite is not required by the minimal starter.

The bundled tools are Goose v2026.6 and Goose-to-Wasm v2026.6-10. Treat the SDK
as a unit: do not mix compiler, runtime sources, generated code, native state,
Wasm or browser hosts across versions. The SDK is checksum-verified and unsigned.
The final public version/channel is assigned separately from private development
candidates.

## Project isolation

Keep `.gandr-version` under version control. `gandr new` writes the selected
version. Managed SDK versions coexist; a default update leaves explicit project
pins intact. Ordinary commands fail for an unavailable pin rather than fetching
or selecting another version silently. A bare copied SDK can be invoked by its
explicit path; managed selection belongs to the installed launcher.

For the managed installation:

```sh
gandr sdk list
gandr sdk current
gandr --version
```

Install an exact available release with `gandr sdk install VERSION`, then select
it for an existing project with `gandr sdk use VERSION /absolute/project/path`.
`VERSION` is a placeholder for a published or configured local-distribution
version, not a literal command argument. `gandr sdk update` changes the installed
default; it is not an application-source migration.

## Upgrade and rollback procedure

1. Save the current source, project pin and last working deployment. Retain the
   old SDK installation. Read the selected release's notes and known limits.
2. In a separate project copy, select the new exact SDK. Run `gandr doctor`,
   `gandr check /absolute/project/path`, `gandr build /absolute/project/path`
   and the application's own tests. For a filesystem site, check its applicable
   `gandr export /absolute/project/path` output too.
3. Rebuild all generated native/Wasm/browser assets together. Do not restore old
   build caches or state images into a different schema. Reload the application
   with a newly produced state image.
4. Adopt the new pin only after checking actual application behavior. To roll
   back, restore the prior source and pin, select that installed version with
   `gandr sdk use OLD_VERSION /absolute/project/path`, and rebuild with it.
   Restore application data from its own backup/migration process when needed.

Pre-1.0 source, experimental profiles, wire/state schemas and extension contracts
may change. Compatibility across independently built historical SDKs is not
established by the synthetic version-selection test. Rollback preserves tool
selection, not automatic data reversal or live-state migration. Existing strict
schema rejection must remain enabled.

## Scope of support

The [profile matrix](profile-matrix.md) is the supported authoring boundary for this
pack. Reproduced correctness or packaging failures in that boundary take
priority over new breadth. There is no support SLA, long-term maintenance
promise, full Solid2 conformance or production HTTP/auth/database certification.
Use [the reporting instructions](reporting.md) for actionable failures.
