// Adapted from Solid 2.0 Reactivity: "Try it: a shipping estimate".
// https://docs.solidjs.com/concepts/reactivity/#try-it-a-shipping-estimate
fn ShippingEstimate(price: i64) {
    signal quantity = 1;
    signal subtotal = quantity * price;
    signal shipping = subtotal >= 50 ? 0: 5;
    signal total = subtotal + shipping;

    return (
        <section>
            <h1>Shipping estimate</h1>
            <button
                onClick={() => quantity = quantity > 1 ? quantity - 1: 1}
            >Less</button>
            <button onClick={() => quantity++}>More</button>
            <p>Quantity: {quantity}</p>
            <p>Subtotal: ${subtotal}</p>
            <p>Shipping: ${shipping}</p>
            <p>Total: ${total}</p>
            <p>{shipping == 0 ? "Free shipping": "Add more for free shipping"}
            </p>
        </section>
    );
}
fn App() { return (
        <ShippingEstimate price={12} />
    );
}
