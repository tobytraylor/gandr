import std;
import solid_model from "../build/resource-contracts/gsx";
import http from "./fixtures/resource-contract";
fn main() {
    var html: u8[>..] = [];
    assert(solid_model::render(html)); assert(http::reads == 1); assert(http::closes == 0); print("successful consumption does not invoke cleanup");
    print("generated SSR scope cleanup hook ran");
}
