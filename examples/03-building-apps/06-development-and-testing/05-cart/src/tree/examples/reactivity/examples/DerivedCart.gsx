// Adapted from Solid 2.0 "Avoid unnecessary effects": derive cart totals.
// https://docs.solidjs.com/guides/avoid-unnecessary-effects/#derive-a-value-instead-of-synchronizing-it
// Boolean discount toggle is an extension; integer arithmetic replaces JS number fractions.
fn App() {
    signal quantity = 1;
    signal discounted: bool = false;
    signal subtotal = quantity * 20;
    signal total = discounted ? subtotal * 9 / 10: subtotal;

    return (
        <section>
            <h1>Derived cart</h1>
            <button onClick={() => quantity++}>Add item</button>
            <button
                onClick={() => discounted = !discounted}
            >Toggle discount</button>
            <p>Quantity: {quantity}</p>
            <p>Subtotal: ${subtotal}</p>
            <p>Total: ${total}</p>
            <p>{discounted ? "Discount applied": "Full price"}</p>
        </section>
    );
}
