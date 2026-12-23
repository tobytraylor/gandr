# GANDR-M005: unterminated imported Goose function

M005 means that the imported Goose scanner reached end of file while parsing a
function body or a block comment inside it. Close the body/comment or remove
the incomplete declaration. A missing body brace is reported at the imported
source end; an unfinished comment points to its opening delimiter. Neither
location is an invented caller GSX expression.

Bad:

```goose {"mode":"skip","reason":"requires the imported helper package context supplied by the focused diagnostic fixture"}
namespace helpers;

fn addOne(value: i64) -> i64 {
    return value + 1;
```

Correct:

```goose {"mode":"skip","reason":"requires the imported helper package context supplied by the focused diagnostic fixture"}
namespace helpers;

fn addOne(value: i64) -> i64 {
    return value + 1;
}
```

The repair is ordinary Goose syntax: close the function body, or remove the
declaration if it is not part of the package. M005 does not add a recovery
syntax or silently accept a truncated helper. The focused imported-module
diagnostic harness supplies the package context for these excerpts.

An unterminated block comment is reported at its opening `/*`, with guidance
to close it using `*/` before closing the function body. Goose block comments
may nest; each opener needs its own closer. Braces and capability words inside
a closed comment are data. This handling is limited to imported helper bodies;
it does not add block comments to GSX expressions or imported signatures.
