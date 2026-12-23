# GANDR-M007: unsupported helper import form

An ordinary portable Goose helper may import `std` directly or another
project-local helper through a quoted relative path. M007 identifies an import
that does not follow this contract. It is not a claim that the same import is
invalid in an ordinary native Goose application.

Bad portable helper:

```goose {"mode":"skip","reason":"requires the portable imported-helper context supplied by the focused diagnostic fixture"}
namespace helpers;
import math;

fn value(base: i64) -> i64 { return base + 1; }
```

Correct when that import is unused:

```goose {"mode":"skip","reason":"requires the portable imported-helper context supplied by the focused diagnostic fixture"}
namespace helpers;
import std;

fn value(base: i64) -> i64 { return base + 1; }
```

For your own helper dependency, use the existing relative form, for example
`import detail from "./detail";`, with a real matching helper package. See
[M018](GANDR-M018.md). Do not rename a native dependency to make it appear
portable. Native resource-adapter headers use their own allowed builtin set;
their M007 repair likewise requires an ordinary relative import for a
non-builtin dependency. This guide does not add package registry resolution,
native capability access or a second alias system.
