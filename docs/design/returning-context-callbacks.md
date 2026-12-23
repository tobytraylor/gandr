# Inherited returning callback projections

This is a bounded B011 composition slice. A component may request an existing
pure returning callback through `from (...)` and invoke it in a render
expression:

```gsx
fn Consumer() from (format: fn(i64) -> i64) {
    return <p>{format(3)}</p>;
}
```

The nearest ordinary ancestor prop supplies the callback; when providers are
nested, the nearest matching prop wins. The callback remains
owned by its declaring component; the consumer receives no function value that
can escape, store state, run an event action, or cross an async/keyed boundary.
Captured parent dependencies remain dependencies of the rendered projection.

`examples/components/ReturningContextCallback.gsx` uses distinct outer and
inner projections, so its exact native `<p>` text is `13` rather than the
outer provider's `103`. It is the source-backed proof.
The native fixture and generated client Wasm resume from a `State[1]` image,
perform zero initial text writes, and update the projected output when the
captured parent signal changes. Missing context, nominal input/result signature
mismatch (including distinct same-shape imported enum results),
event invocation and impure/helper callback bodies remain rejected. This does
not add a second context syntax or general callback/lifetime API.
