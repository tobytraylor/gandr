// Package-owned controlled text field. The caller owns value and receives
// bounded UTF-8 updates through the existing typed string callback ABI.
fn TextField<onEdit: fn(string)>(value: string, label: string, disabled: bool) {
    return (
        <label class="gandr-text-field">
            <span>{label}</span>
            <input
                type="text"
                value={value}
                disabled={disabled}
                onInput={(event) => onEdit(event.currentTarget.value)}
            />
        </label>
    );
}
