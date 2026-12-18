// An icon-only button requires an accessible label. The caller supplies the
// icon/content as Children so the primitive does not depend on an icon set.
fn IconButton<onActivate: fn(i64)>(
    children: Children,
    label: string,
    disabled: bool
) {
    return (
        <button
            class="gandr-icon-button"
            type="button"
            aria-label={label}
            disabled={disabled}
            onClick={() => onActivate(1)}
        >
        {children}
        </button>
    );
}
