# GANDR-M006: compile-time capability in a portable imported helper

M006 means that a portable imported Goose helper contains a compile-time
capability token such as `embed_file`, `embed_shader`, `embed`, or `compile`.
Those names can make the module depend on native build inputs that cannot be
tracked as a shared GSX/Wasm helper. Move the operation to an established
native-only boundary rather than importing it as portable application code.

Bad:

```goose {"mode":"skip","reason":"requires a portable imported-module context; the capability token is rejected before ordinary helper lowering"}
namespace helpers;

fn load(value: i64) -> i64 {
    return compile(value);
}
```

The scanner matches capability names as tokens, not substrings in data. A
quoted value such as `"embed_file"`, a comment mentioning `compile`, or a
quoted brace/EOF sentinel is ordinary data and does not trigger M006.
Inside imported function bodies, ordinary and nested Goose block comments
are skipped too. A real capability token after the closing comment is still
rejected. Unterminated block comments produce [M005](GANDR-M005.md) at their
opening delimiter rather than treating comment words as operations.

Correct portable helper:

```goose {"mode":"skip","reason":"requires the imported-module context supplied by the focused diagnostic fixture"}
namespace helpers;

fn copy(value: const u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    result.append(value);
    return result;
}
```

Pass data into a portable helper through its existing typed parameters; do not
make the helper read a file or run a native directive implicitly. If a real
application needs embedded files, shaders, or another host build capability,
keep that operation behind Gandr's established native-only capability or
server boundary and track its dependencies there. M006 is not a new macro API
and does not grant permission to run native directives in shared GSX/Wasm.
