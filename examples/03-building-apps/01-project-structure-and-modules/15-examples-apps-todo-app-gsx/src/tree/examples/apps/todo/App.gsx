// Bounded browser-persistent Todo application. The collection profile owns
// rows, filtering and mutations; browser capabilities only provide input and
// storage bytes.
struct Todo { id: i64, title: string, done: bool }

fn todoKey(todo: Todo) -> i64 { return todo.id; }

fn App() {
    signal tasks: Todo[>..] = loadTasks();
    signal filter = 0;
    effect(tasks) { value => saveTasks(value); }
    return (
        <main id="todo-app">
            <h1>Gandr Todo</h1>
            <div>
                <input
                    id="new-title"
                    type="text"
                    value=""
                    aria-label="New task"
                />
                <button
                    onClick={
                        () => update(tasks) {
                            draft => appendTask(draft, inputValue("new-title"));
                        }
                    }
                >Add</button>
            </div>
            <nav aria-label="Todo filter">
                <button
                    aria-pressed={filter == 0}
                    onClick={() => filter = 0}
                >All</button>
                <button
                    aria-pressed={filter == 1}
                    onClick={() => filter = 1}
                >Active</button>
                <button
                    aria-pressed={filter == 2}
                    onClick={() => filter = 2}
                >Completed</button>
            </nav>
            <ul>
                <For each={tasks} keyed={todoKey}>
                    {
                        task =>
                        <li
                            class={
                                filter == 1 && task.done || filter == 2 && !task.done ? "is-hidden": task.done ? "is-complete": ""
                            }
                        >
                            <input
                                type="text"
                                value={task.title}
                                aria-label="Edit task"
                                onInput={
                                    () => update(tasks) {
                                        draft => setTaskTitle(
                                            draft,
                                            task.id,
                                            inputValue()
                                        );
                                    }
                                }
                            />
                            <button
                                aria-pressed={task.done}
                                onClick={
                                    () => update(tasks) {
                                        draft => toggleTask(draft, task.id);
                                    }
                                }
                            >{task.done ? "Undo": "Complete"}</button>
                            <button
                                onClick={
                                    () => update(tasks) {
                                        draft => removeTask(draft, task.id);
                                    }
                                }
                            >Delete</button>
                        </li>
                    }
                </For>
            </ul>
            <p>{
                tasks.len == 0 ? "Add your first task above.": "Changes are saved in this browser."
            }
            </p>
            <button
                onClick={
                    () => update(tasks) { draft => clearCompleted(draft); }
                }
            >Clear completed</button>
            <p>
                <a href="/examples/todo">Source and project files</a>
            </p>
        </main>
    );
}
