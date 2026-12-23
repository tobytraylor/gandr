# Record-input returning projections (B011)

The bounded returning-callback projection accepts a declared record as its
input while retaining the existing scalar-result restriction:

```gsx
struct Profile { age: i64 }

fn Badge<isAdult: fn(Profile) -> bool>(profile: Profile) {
    return <p>{isAdult(profile) ? "adult" : "minor"}</p>;
}
```

This reuses the existing pure callback specialization. The call is lowered in
the owning component's environment, so the record is not copied into a child
callback object and no callback value or record handle is added to serialized
state. Record identity remains nominal: a same-shaped declared record is not a
valid substitute.

The callback must still contain exactly one return expression and may not call
helpers, acquire resources, suspend, write state, escape, or participate in an
async, collection, server/RPC, or context-returning profile. Results remain
`i64`, `bool`, or bounded owned `string`; record-valued results are not part of
this increment. Nested record fields and bounded text members are accepted only
through the existing record member lowering and remain subject to its normal
field/dependency bounds.

The source-backed proof is
[`ReturningRecordProjection.gsx`](../../examples/components/ReturningRecordProjection.gsx).
It checks native SSR, executed generated Wasm, a changed record value, a changed
captured parent signal, and nominal mismatch rejection.
