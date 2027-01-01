---
title: "Context / Gandr"
description: "The from clause for nominal values inherited from rendered component ancestors."
eyebrow: "COMPOSITION REFERENCE"
---

# Context

## Syntax

```gsx
fn Greeting() from (locale: i64) {
    return <p>{locale}</p>;
}
```

At composition time, Gandr resolves `locale` to the nearest output ancestor
whose ordinary public prop has the same name. Its nominal type is then checked;
an incompatible nearer provider is a compile error, not a reason to skip to an
outer provider. This is rendered
component ancestry, not the lexical environment of the caller that supplied a
[`Children`](children.md) slot. The inherited value keeps the reactive dependencies
of the supplied prop.

## Provider shape

There is no special provider component or runtime registry. Any component with
an ordinary typed prop can supply a context value to a descendant:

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

The consumer can read the value but cannot assign to it. Missing providers and
name/type mismatches are compile errors. A context-derived value is not
implicitly re-provided by an intermediate component; explicitly pass it as an
ordinary prop to establish a new provider edge.
For a missing provider, run `gandr guide GANDR-R005` for the repair example.

For a checked scalar read, editor hover shows the inherited type and Go to
Definition opens the consumer's `from` declaration. The declaration applies
regardless of which ancestor instance supplies the value.

## Current bounds

Job-free conditional and private non-streaming async views support inherited
`i64` and `bool` values. Gandr checks every compiled [`Show`](show.md) branch, including
branches hidden at startup. If an inherited value comes from an async signal,
it follows that signal's publication and refresh rules. Actions, server-function
views, streamed views and runtime-sized collection views reject `from`.

The default synchronous profile accepts `i64`, `bool`, bounded owned `string`,
declared records, imported fieldless enums, and typed callback signatures.
Inherited callbacks retain their original owner and parameter type; they are not
escaping function values. Synchronous keyed rows can inherit void callbacks;
reordering retains the owner and removed generations reject late events. See
the [keyed callback example](../../examples/reactivity/KeyedContextCallbacks.gsx).
The default synchronous profile also supports bounded pure returning callbacks
through `from`, using the same scalar input/result signatures as returning
callback props. The nearest named callback prop wins, its captured dependencies
remain reactive, and the declaring component retains ownership:

<!-- gandr:example {"ref":"ExampleReturningContextCallbackPlayer"} -->

```gsx
fn Provider<format: fn(i64) -> i64>(children: Children) {
    return
    <section>{children}</section>
    ;
}

fn Consumer() from(format: fn(i64) -> i64) {
    return
    <p>{format(3)}</p>
    ;
}

fn App() {
    signal offset = 10;
    fn outer(value: i64) -> i64 { return value + 100; }
    fn inner(value: i64) -> i64 { return value + offset; }
    return (
        <main>
            <button onClick={() => offset += 1}>Offset</button>
            <Provider format={outer}>
                <Provider format={inner}>
                    <Consumer />
                </Provider>
            </Provider>
        </main>
    );
}
```
<!-- /gandr:example -->

The generated example returns `13` initially and `14` after **Offset**; its
inner callback shadows the outer callback. Keyed returning context, inherited
callbacks in async views, escaping callbacks and helper/resource calls remain unsupported. It does not define a
`provide` keyword, global provider lookup, structural interfaces, method
dictionaries, or a writable setter.
