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
