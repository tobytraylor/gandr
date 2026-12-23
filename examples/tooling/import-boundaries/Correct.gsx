import portable from "./portable";

fn App() {
    let value = portable::make();
    let total = portable::score(value) + portable::addOne(0);
    return <p>{total}</p>;
}
