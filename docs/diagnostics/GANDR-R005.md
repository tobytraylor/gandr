# GANDR-R005 Required ancestor prop

A component with `from (region: i64)` requires a rendered ancestor that
supplies an ordinary prop named `region` with type `i64`. This composition
fails at the declaration of the requirement.

```gsx {"id":"diagnostic-r005-missing","mode":"reject","diagnostic":"GANDR-R005"}
fn RegionBadge() from (region: i64) {
    return <p>{region}</p>;
}

fn App() {
    return <RegionBadge />;
}
```

Render the consumer beneath a component that declares and receives the prop.
The provider can pass a source signal or another expression as its prop.

```gsx {"id":"diagnostic-r005-repair","mode":"compile"}
fn RegionBadge() from (region: i64) {
    return <p>{region}</p>;
}

fn RegionPanel(region: i64) {
    return <section><RegionBadge /></section>;
}

fn App() {
    signal region = 7;
    return <RegionPanel region={region} />;
}
```

The nearest ancestor with the name supplies the value. If that prop has an
incompatible type, fix its declaration or use a different name. Gandr also
checks consumers in branches that start hidden.
