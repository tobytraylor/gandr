// Native disclosure primitive. details/summary provide keyboard support,
// focus behavior and state restoration without a client callback runtime.
fn Accordion(title: string, children: Children) {
    return (
        <details class="gandr-accordion">
            <summary>{title}</summary>
            <div class="gandr-accordion-content">{children}</div>
        </details>
    );
}
