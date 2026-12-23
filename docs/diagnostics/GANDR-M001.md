# GANDR-M001: borrowed text result in an imported helper

The portable imported-helper bridge requires an owned text result. It rejects
`const` result types at the result token, even when the helper is unused. A
borrowed Goose slice is not the owned value copied into Gandr state.

Bad:

```goose {"mode":"skip","reason":"requires the imported helper context supplied by the focused diagnostic fixture"}
namespace helpers;

fn copy(value: const u8[:]) -> const u8[:] {
    return value;
}
```

Correct:

```goose {"mode":"skip","reason":"requires the imported helper context supplied by the focused diagnostic fixture"}
namespace helpers;

fn copy(value: const u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    result.append(value);
    return result;
}
```

Keep the parameter borrowed for the synchronous call and copy the result into
an owned Goose array before returning. `u8[>..]` is Goose's owned resizable
array spelling; it does not declare an arbitrary-size Gandr state string.
The generated adapter still checks UTF-8 and the selected profile's text
capacity. This repair adds no borrowed state, escaping slice, RPC codec or
new async ownership rule. The focused default-profile native/Wasm proof uses
the same helper signature and a Unicode value.
