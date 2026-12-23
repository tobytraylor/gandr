import ffi from "./ffi";

fn App() {
    return <p>{ffi::addOne(1)}</p>;
}
