// Small native button primitive. The callback receives 1 for an activation.
// Styling is package-owned CSS and keyboard semantics stay native.
fn Button<onActivate: fn(i64)>(children: Children, disabled: bool) {
    return (
        <button
            class="gandr-button"
            type="button"
            disabled={disabled}
            onClick={() => onActivate(1)}
        >
        {children}
        </button>
    );
}
