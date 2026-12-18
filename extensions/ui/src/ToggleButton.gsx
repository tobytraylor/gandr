// Experimental caller-owned toggle. Native button keyboard behavior is kept;
// the callback receives the next pressed value as bool.
fn ToggleButton<onToggle: fn(bool)>(
    children: Children,
    pressed: bool,
    disabled: bool
) {
    return (
        <button
            class="gandr-toggle-button"
            type="button"
            aria-pressed={pressed}
            disabled={disabled}
            onClick={() => onToggle(!pressed)}
        >
        {children}
        </button>
    );
}
