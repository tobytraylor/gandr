# GANDR-M023: argument type mismatch

The argument at the reported position must have the declared nominal type. For
imported helpers, the diagnostic includes the qualified helper name and both
nominal types; do not rely on numeric casts for enums or records.

This code also covers imported Goose helper calls in ordinary GSX. For example,
`helpers::adjust(true)` reports `helpers::adjust argument 1 expects i64,
received bool` when `adjust` declares an `i64` parameter. Match the declared type;
similarly shaped records and distinct enums are still nominally different types.

The examples below use async functions and require the async compiler profile.

Bad:

```gsx {"id":"diagnostic-m023-bad","mode":"skip","reason":"requires the async compiler profile; the default documentation compiler does not select profiles"}
async fn score(value: bool) -> i64 { if value { return 1; } return 0; }
async fn App(id: i64) -> i64 { return score(id); }
```

Correct:

```gsx {"id":"diagnostic-m023-correct","mode":"skip","reason":"requires the async compiler profile; the default documentation compiler does not select profiles"}
async fn score(value: bool) -> i64 { if value { return 1; } return 0; }
async fn App(id: i64) -> i64 { return score(id > 0); }
```

Run the async profile with `gsxc SOURCE --async --support CAPABILITIES.goose`.
