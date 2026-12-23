# GANDR-M023: async argument type mismatch

The argument at the reported position must have the declared nominal type. For
imported helpers, the diagnostic includes the qualified helper name and both
nominal types; do not rely on numeric casts for enums or records.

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
