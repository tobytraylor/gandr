import helpers from "./helpers";

fn Card(value: i64) {
    return
    <p>{value}</p>
    ;
}

fn App() {
    let first = helpers::adjust(1);
    let second = helpers::adjust(2);
    return <>
        <Card value={first}></Card>
        <Card value={second} />
    </>;
}
