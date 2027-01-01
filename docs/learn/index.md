---
title: "Meet Gandr / Documentation"
description: "Learn Gandr signals, compilation, runtime foundations and local setup."
eyebrow: "START HERE / EARLY PREVIEW"
---

<a id="introduction"></a>

# Meet Gandr

Gandr is a full-stack reactive framework built on Goose. It compiles the
server to native code and browser interactions to WebAssembly.

<a id="goose-start"></a>

## Start here

1. [Install Gandr and run a project](quick-start.md).
2. [Write your first component](first-component.md).
3. [Follow the learning path](learning-path.md) through state, async work and routing.

New to Goose? [Run your first Goose program](goose.md), then learn how it stores arrays and borrows slices.
Use the [glossary](glossary.md) to look up terms.

<a id="state"></a>

## Signals in a component

<!-- gandr:example {"ref":"ExampleIntroCounterPlayer"} -->

**`website/snippets/Counter.gsx`**

```gsx
fn Counter() {
    signal count = 0;
    signal doubled = count * 2;
    return (
        <div>
            <div>
                <span>{count}</span>
                <span>× 2 =
                    <strong>{doubled}</strong>
                </span>
            </div>
            <button onClick={() => count++}>+1</button>
            <button
                disabled={count == 0}
                onClick={() => count = 0}
            >Reset</button>
        </div>
    );
}
```
<!-- /gandr:example -->

`count` is writable state. `doubled` reads it, so Gandr tracks the dependency
and updates the affected text when `count` changes. See the
[signal reference](../reference/signal.md) for reads, writes and derivations.

<a id="motivation"></a>

## About Gandr

Read [Why Gandr](why-gandr.md) for the framework's design and
[Why Goose](why-goose.md) for the choice of language.
See [Features](/features) for the current preview and [Roadmap](/roadmap)
for planned work.

To work on Gandr itself, see [Building Gandr and the website](../contributing/development.md).
