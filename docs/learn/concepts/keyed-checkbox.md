---
title: "Keyed row checkbox state / Gandr"
description: "Keep checkbox state with keyed rows while rejecting stale row events."
eyebrow: "CONCEPTS"
---

# Keyed row checkbox state

Checkbox events can update row-owned state while keyed reconciliation preserves it by key.

## Checked events follow row identity

Checkbox events can update state owned by a keyed row. The row receives the
typed `event.currentTarget.checked` value, while the keyed runtime checks the
row generation before applying it. Reordering preserves the row state by key;
events from a removed row are ignored.

<!-- gandr:example {"ref":"ExampleKeyedCheckboxPlayer"} -->

**`examples/reactivity/examples/KeyedCheckbox.gsx`**

```gsx
// B271: row-owned checkbox state retained by key across reorder/removal.
struct Task { id: i64, title: string, done: bool }

fn taskKey(task: Task) -> i64 { return task.id; }

fn TaskRow(task: Task) {
    signal done = untrack(task.done);
    return (
        <li>
            <label>
                <input
                    type="checkbox"
                    checked={done}
                    onChange={(event) => done = event.currentTarget.checked}
                />
                <span>{task.title}</span>
            </label>
        </li>
    );
}

fn App() {
    signal tasks = [
        Task { id: 1, title: "Write example", done: false },
        Task { id: 2, title: "Review example", done: true },
    ];
    return (
        <section>
            <button
                disabled={tasks.len < 2}
                onClick={() => tasks = [tasks[1], tasks[0]]}
            >Reverse</button>
            <button
                disabled={tasks.len < 2}
                onClick={() => tasks = [tasks[1]]}
            >Remove first</button>
            <button
                onClick={
                    () => tasks = [
                        Task { id: 1, title: "Write example", done: false },
                        Task { id: 2, title: "Review example", done: true }
                    ]
                }
            >Restore rows</button>
            <ul>
                <For each={tasks} keyed={taskKey}>
                    {task =>
                        <TaskRow task={task} />
                    }
                </For>
            </ul>
        </section>
    );
}
```
<!-- /gandr:example -->

Restore rows adds back missing keys while keeping local state for keys still
present. A removed key starts with fresh local state when it returns.

This is the bounded default keyed-record slice. Nested lists, collection-profile
form events and keyed select/radio events remain unsupported; see the [roadmap](../../design/release-plan.md).
