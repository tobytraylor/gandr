import shared from "./shared";

resource Lifecycle {
    issuer shared::lifecycle() -> Lifecycle;
    consume shared::lifecycle(Lifecycle) -> i64;
    cleanup shared::close(Lifecycle) -> bool;
}

fn App() {
    let lifecycle = shared::lifecycle();
    let value = shared::lifecycle(lifecycle);
    return <p>{value}</p>;
}
