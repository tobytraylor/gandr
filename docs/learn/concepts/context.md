---
title: "Ancestor context values / Gandr"
description: "Read a nominal value from the nearest rendered ancestor without a global provider registry."
eyebrow: "CONCEPTS"
---

# Ancestor context values

A component can use a [`from`](../../reference/context.md#syntax) clause to
read a prop from a rendered ancestor. Here, `Greeting` reads `locale` from
`LocaleProvider` and displays **Locale: 1**.

<!-- gandr:example {"id":"context-single-provider","mode":"compile"} -->
```gsx
fn LocaleProvider(locale: i64, children: Children) {
    return <section>{children}</section>;
}

fn Greeting() from(locale: i64) {
    return <p>Locale: {locale}</p>;
}

fn App() {
    return <LocaleProvider locale={1}>
        <Greeting />
    </LocaleProvider>;
}
```
<!-- /gandr:example -->

The provider's prop and the consumer's requirement must have the same name
and type. Gandr reports a compile error when the component has no matching
ancestor or the prop has a different type.

## Use the nearest provider

When two rendered ancestors supply the same prop, the nearest one wins.
Lookup follows rendered ancestry through forwarded
[`Children`](../../reference/children.md). A local variable cannot supply
context.

<!-- gandr:example {"ref":"ExampleAncestorContextPlayer"} -->

**`examples/reactivity/AncestorContext.gsx`**

```gsx
fn LocaleProvider(locale: i64, children: Children) {
    return <section>{children}</section>;
}

struct RecordLocale { code: i64 }

fn RecordProvider(locale: RecordLocale, children: Children) {
    return <section>{children}</section>;
}

fn RecordGreeting() from(locale: RecordLocale) {
    return <p>Record locale: {locale.code}</p>;
}

fn Relay(children: Children) {
    return <div>{children}</div>;
}

fn LocalWrapper(children: Children) {
    let locale = 99;
    return <aside>{children}</aside>;
}

fn Greeting() from(locale: i64) {
    return <p>Locale: {locale}</p>;
}

fn PrimitiveProvider(label: string, active: bool, children: Children) {
    return <section>{children}</section>;
}

fn PrimitiveGreeting() from(label: string, active: bool) {
    return <>
        <p>Label: {label}</p>
        <p>Active: {active}</p>
    </>;
}

fn App() {
    signal outer = 1;
    signal inner = 2;
    signal record = RecordLocale { code: 8 };
    signal label = "Ada";
    signal active = false;
    return <>
        <LocaleProvider locale={outer}>
            <Relay>
                <LocaleProvider locale={inner}>
                    <LocalWrapper>
                        <Greeting />
                    </LocalWrapper>
                    <button onClick={() => inner++}>Inner</button>
                </LocaleProvider>
            </Relay>
            <button onClick={() => outer++}>Outer</button>
        </LocaleProvider>
        <RecordProvider locale={record}>
            <RecordGreeting />
            <button onClick={
                () => record = RecordLocale { code: record.code + 1 }
            }>Record</button>
        </RecordProvider>
        <PrimitiveProvider label={label} active={active}>
            <PrimitiveGreeting />
            <button onClick={() => label = "Bea π 🪿"}>Label</button>
            <button onClick={() => active = !active}>Active</button>
        </PrimitiveProvider>
    </>;
}
```
<!-- /gandr:example -->

Try the **Inner** and **Outer** buttons. `Greeting` starts at `2` and updates
only when the inner provider changes. `RecordGreeting` reads a record, and
`PrimitiveGreeting` reads text and a boolean. Context bindings are read-only
and update with the provider's value. Pass a value as an ordinary prop to
provide it again from an intermediate component.

The default synchronous profile also supports imported fieldless enums and
typed callbacks. Job-free conditional and supported async views check
required integer and boolean context even in initially hidden branches.

## Call the ancestor without moving its state

An inherited typed callback lets a descendant request a change while the
ancestor keeps authority over its signal:

<!-- gandr:example {"ref":"ExampleContextCallbackPlayer"} -->

**`examples/reactivity/ContextCallback.gsx`**

```gsx
// A typed callback can be inherited through output ancestry without escaping its owner.
fn Provider<onSelect: fn(i64)>(children: Children) {
    return <section>{children}</section>;
}

fn Consumer() from(onSelect: fn(i64)) {
    return <button onClick={() => onSelect(5)}>Select</button>;
}

fn App() {
    signal total = 0;
    fn select(value: i64) { total += value; }
    return <>
        <p>Total: {total}</p>
        <Provider onSelect={select}>
            <Consumer />
        </Provider>
    </>;
}
```
<!-- /gandr:example -->

Clicking **Select** stages the owner's `total` update. The callback retains its
original owner through the provider; it does not become an escaping function
value. The same lookup works in synchronous keyed rows. A pure returning
callback can also be inherited by a default synchronous consumer:

<!-- gandr:example {"ref":"ExampleReturningContextCallbackPlayer"} -->

```gsx
fn Provider<format: fn(i64) -> i64>(children: Children) {
    return <section>{children}</section>;
}

fn Consumer() from(format: fn(i64) -> i64) {
    return <p>{format(3)}</p>;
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

The example resolves the nearest `format` prop, so the inner projection gives
`13` and the **Offset** update gives `14`; the outer projection is not selected.
The declaring component remains the callback owner and captured signals stay reactive.
Keyed returning context, async context, escaping callbacks and helper/resource
calls remain unsupported.

## Inherit operations inside keyed rows

The row supplies the nearest callback prop, so **Inherited** adds 10 to the
parent total rather than calling the outer provider that would add 100.
**Inherited local** invokes a handler declared by that row and changes only
its own click count. Reverse the rows: the count stays with its key. Removing
a row retires both its local and inherited events.

<!-- gandr:example {"ref":"ExampleKeyedContextCallbacksPlayer"} -->

**`examples/reactivity/KeyedContextCallbacks.gsx`**

```gsx
// A keyed row can resolve a parent-owned callback through output ancestry.
// The callback remains owned by the nearest public row prop.
struct User { id: i64, amount: i64 }

fn userKey(user: User) -> i64 { return user.id; }

fn Inherited() from(onChange: fn(i64)) {
    return <button onClick={() => onChange(1)}>Inherited</button>;
}

fn LocalInherited() from(onLocal: fn(i64)) {
    return <button onClick={() => onLocal(1)}>Inherited local</button>;
}

fn LocalProvider<onLocal: fn(i64)>(children: Children) {
    return <>{children}</>;
}

fn Outer<onChange: fn(i64)>(children: Children) {
    return <section>{children}</section>;
}

fn UserRow<onChange: fn(i64)>(user: User) {
    signal clicks = 0;
    fn rowLocal(value: i64) { clicks += value; }
    return
    <li>
        <span>{user.amount}</span>
        <button onClick={() => clicks++}>Local {clicks}</button>
        <Inherited />
        <LocalProvider onLocal={rowLocal}>
            <LocalInherited />
        </LocalProvider>
    </li>
    ;
}

fn App() {
    signal total = 0;
    signal users = [User { id: 1, amount: 10 }, User { id: 2, amount: 20 }];
    fn outerChange(value: i64) { total += value * 100; }
    fn rowChange(value: i64) { total += value * 10; }
    return
    <Outer onChange={outerChange}>
        <section>
            <p>Total {total}</p>
            <button
                disabled={users.len < 2}
                onClick={() => users = [users[1], users[0]]}
            >Reverse</button>
            <button disabled={users.len < 2} onClick={() => users = [users[1]]}>Remove first</button>
            <ul>
                <For each={users} keyed={userKey}>
                    {user =>
                        <UserRow user={user} onChange={rowChange} />
                    }
                </For>
            </ul>
        </section>
    </Outer>
    ;
}
```
<!-- /gandr:example -->
