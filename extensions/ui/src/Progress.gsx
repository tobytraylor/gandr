// Determinate progress indicator. Native progress semantics and rendering are
// retained; the caller owns the value and max signals.
fn Progress(value: i64, max: i64, label: string) {
    return (
        <progress
            class="gandr-progress"
            value={value}
            max={max}
            aria-label={label}
        ></progress>
    );
}
