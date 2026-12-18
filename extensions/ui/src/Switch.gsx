// Experimental caller-owned switch. The explicit switch role and checked
// state make the native button understandable to assistive technology.
fn Switch<onToggle: fn(bool)>(
    children: Children,
    checked: bool,
    disabled: bool,
    label: string
) {
    return (
        <button
            class="gandr-switch"
            type="button"
            role="switch"
            aria-label={label}
            aria-checked={checked}
            disabled={disabled}
            onClick={() => onToggle(!checked)}
        >
            <span class="gandr-switch-track" aria-hidden="true">
                <span class="gandr-switch-thumb"></span>
            </span>
            {children}
        </button>
    );
}
