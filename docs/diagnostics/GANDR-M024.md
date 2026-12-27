# GANDR-M024: argument count mismatch

Async calls have a fixed declared arity. Pass exactly that many public
arguments; a server `RequestContext` is supplied implicitly and is not counted
as a public argument.

Imported Goose helper calls in ordinary GSX use this code too. The diagnostic
names the qualified helper and reports both the declared and supplied counts.
Pass all declared arguments; extra arguments and omitted arguments are errors.

The examples below use async functions and require the async compiler profile.

Bad:

```gsx {"id":"diagnostic-m024-bad","mode":"skip","reason":"requires the async compiler profile; the default documentation compiler does not select profiles"}
async fn add(left: i64, right: i64) -> i64 { return left + right; }
async fn App(id: i64) -> i64 { return add(id); }
```

Correct:

```gsx {"id":"diagnostic-m024-correct","mode":"skip","reason":"requires the async compiler profile; the default documentation compiler does not select profiles"}
async fn add(left: i64, right: i64) -> i64 { return left + right; }
async fn App(id: i64) -> i64 { return add(id, 1); }
```

Run the async profile with `gsxc SOURCE --async --support CAPABILITIES.goose`.
