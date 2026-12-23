# GANDR-M017: native build sidecar in a portable imported package

M017 means that the portable imported Goose package has a matching native
`.build` sidecar. Gandr rejects the package from a shared GSX/Wasm helper
closure because the sidecar can select native compilation inputs that have no
portable browser representation. Presence is enough to reject it: an empty
sidecar or one with `c_sources=[]` is still metadata for this check.

Bad package context:

```text {"mode":"skip","reason":"requires the imported package directory and matching helpers.build sidecar supplied by the focused diagnostic fixture"}
helpers/helpers.goose
helpers/helpers.build
```

The helper source itself may be ordinary Goose:

```goose {"mode":"skip","reason":"requires the imported package directory and matching helpers.build sidecar supplied by the focused diagnostic fixture"}
namespace helpers;

fn addOne(value: i64) -> i64 { return value + 1; }
```

Correct portable package context:

```text {"mode":"skip","reason":"requires the imported package directory without its matching native sidecar"}
helpers/helpers.goose
```

Remove the sidecar only when it is genuinely unnecessary. If the helper needs
native C sources or other host-specific build inputs, keep it behind an
established native-only capability or server boundary rather than importing it
as a shared portable helper. M017 does not claim that ordinary Goose forbids
`.build` files, and it does not introduce a new native/server API.

The diagnostic location identifies the imported Goose namespace/package
context. It does not fabricate a source position inside a sidecar file.
