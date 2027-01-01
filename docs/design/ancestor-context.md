# Ancestor context values

Gandr's first context slice uses an explicit `from` clause on a component. A
consumer declares the nominal scalar or record value it requires, and the
compiler resolves the nearest output ancestor that has an ordinary public prop
with the same name and type:

```gsx
fn LocaleProvider(locale: i64, children: Children) {
    return <section>{children}</section>;
}

fn Greeting() from (locale: i64) {
    return <p>Locale: {locale}</p>;
}

fn App() {
    signal locale = 7;
    return <LocaleProvider locale={locale}><Greeting /></LocaleProvider>;
}
```

The value is read-only in the consumer, but it retains the provider value's
dependency information, so updates use the same reactive source. Resolution
follows rendered component ancestry, including forwarded `Children`, rather
than the lexical caller. Missing or incompatible values are compile errors.
The job-free conditional and private non-streaming async profiles admit
inherited `i64` and `bool` values and check required providers even in initially
hidden branches. The shared app-state fixture exercises inherited values across
updates and remounts, including an async refresh that publishes the result to
the root and descendant together.

This is deliberately a small, nominal slice: it supports `i64`, `bool`,
`string`, and declared scalar records. It has no global provider registry,
`provide` keyword, structural interfaces, method dictionaries, or writable
context setter. A context-derived binding is not implicitly re-provided by an
intermediate component; pass it as an ordinary prop when that is desired.

## Typed callback context

The same bounded lookup can carry an existing typed callback handle:

```gsx
fn Provider<onSelect: fn(i64)>(children: Children) {
    return <section>{children}</section>;
}

fn Consumer() from (onSelect: fn(i64)) {
    return <button onClick={() => onSelect(5)}>Select</button>;
}
```

The callback remains owned by the component that declared the handler. The
descendant only dispatches the existing handle, and the compiler checks the
signature. This does not make function values generally escapable and does not
introduce a setter or a second callback API.
