fn Provider<reset: fn()>(children: Children) { return <section>{children}</section>; }
fn Consumer() from (reset: fn()) { return <button onClick={() => reset()}>Reset</button>; }
fn App() { signal total = 1; fn reset() { total = 0; } return <Provider reset={reset}><Consumer /></Provider>; }
