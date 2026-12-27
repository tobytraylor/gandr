// Adapted from Solid 2.0 Components and JSX: Props / LineItem.
// https://docs.solidjs.com/concepts/components-and-jsx/#props
// Product object is reduced to integer price and quantity in this prototype.
fn LineItem(price: i64, quantity: i64) {
    signal lineTotal = price * quantity;
    return (
        <p>Quantity: {quantity} · Line total: ${lineTotal}</p>
    );
}
fn Cart(quantity: i64) {
    return (
        <section>
            <LineItem price={12} quantity={quantity} />
        </section>
    );
}
fn App() {
    signal quantity = 1;
    return (
        <section>
            <h1>Live component props</h1>
            <button onClick={() => quantity++}>Add item</button>
            <Cart quantity={quantity} />
            <LineItem price={5} quantity={quantity + 1} />
        </section>
    );
}
