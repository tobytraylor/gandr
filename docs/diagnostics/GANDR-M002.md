# GANDR-M002: unsupported imported text parameter

Portable imported text parameters use `const u8[:]`. Mutable slices and owned
array parameters do not match this bridge contract. M002 also rejects a
`const` parameter whose element type is not `u8`; it is not a general ban on
ordinary Goose parameters.

Bad:

```goose {"mode":"skip","reason":"requires the imported helper context supplied by the focused diagnostic fixture"}
namespace helpers;

fn length(value: u8[:]) -> i64 {
    return value.len;
}
```

Correct:

```goose {"mode":"skip","reason":"requires the imported helper context supplied by the focused diagnostic fixture"}
namespace helpers;

fn length(value: const u8[:]) -> i64 {
    return value.len;
}
```

The borrowed bytes are available during the synchronous helper call. Return
an owned `u8[>..]` if the result needs to contain text, as shown in
[M001](GANDR-M001.md). Do not retain the input slice or use it to mutate GSX
state. Changing the signature does not make arbitrary slices, native memory,
general captured values or unsupported profile combinations portable.
