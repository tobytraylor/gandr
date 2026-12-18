// Async-view form bridge: checked events use the same typed event.currentTarget
// shape as the static profile while the signal remains an async result.
fn App() {
    signal id = 17;
    signal enabled = check(id, 10, true);
    return (
        <label>
            <input
                type="checkbox"
                checked={enabled}
                onChange={(event) => id = event.currentTarget.checked ? 17: 18}
            />
            {enabled}
        </label>
    );
}
