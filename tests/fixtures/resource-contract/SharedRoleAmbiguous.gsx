import shared from "./shared";

resource BadRole {
    issuer shared::first() -> BadRole;
    consume shared::close(BadRole) -> bool;
    cleanup shared::close(BadRole) -> bool;
}

fn App() { return <p>ambiguous role</p>; }
