// Caller-owned native checkbox using the existing bool event ABI.
fn Checkbox<onChange: fn(bool)>(
    checked: bool,
    label: string,
    disabled: bool
) {
    return (
        <label class="gandr-checkbox">
            <input
                type="checkbox"
                checked={checked}
                disabled={disabled}
                onChange={(event) => onChange(event.currentTarget.checked)}
            />
            {label}
        </label>
    );
}
