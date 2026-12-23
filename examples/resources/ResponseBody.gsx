import body_adapter from "./body_adapter";

resource ResponseBody {
    issuer body_adapter::open() -> ResponseBody;
    inspect body_adapter::is_open(ResponseBody) -> bool;
    consume body_adapter::read(ResponseBody) -> i64;
    cleanup body_adapter::close(ResponseBody) -> bool;
}

fn App() {
    let body = body_adapter::open();
    let is_open = body_adapter::is_open(body);
    let value = body_adapter::read(body);
    return <>
        <p>Body open: {is_open}</p>
        <p>Body value: {value}</p>
    </>;
}
