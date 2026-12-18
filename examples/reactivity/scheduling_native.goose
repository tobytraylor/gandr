// Native scheduling conformance. This imports the same generated model as Wasm.
import std;
import solid_model from "../../build/scheduling";
var flushes: i64 = 0;
fn observe(s: solid_model::State&, q: solid_model::Writes&) -> u64 {
    let dirty = solid_model::commit(s, q); flushes++;
    assert(solid_model::read(s, 0) == 7 && solid_model::read(s, 1) == 14);
    return dirty;
}
fn main() {
    var s = solid_model::initial(); var q = solid_model::Writes {};
    solid_model::stage(s, q, 0, solid_model::commit);
    assert(q.mask != 0 && solid_model::read(s, 0) == 0 && solid_model::read(s, 1) == 0);
    let mask = q.mask; let preview = solid_model::project(s, q);
    assert(solid_model::read(preview, 0) == 5 && solid_model::read(preview, 1) == 10 && q.mask == mask);
    assert(solid_model::read(s, 0) == 0 && solid_model::valid(s));
    solid_model::commit(s, q);
    assert(q.mask == 0 && solid_model::read(s, 0) == 5 && solid_model::read(s, 2) == 0 && solid_model::read(s, 5) == 10);
    print("PASS native staging, pure projection and atomic commit");

    solid_model::stage(s, q, 1, solid_model::commit); solid_model::commit(s, q);
    assert(solid_model::read(s, 0) == 7);
    solid_model::stage(s, q, 2, solid_model::commit); solid_model::commit(s, q);
    assert(solid_model::read(s, 0) == 8);
    print("PASS native compound updates accumulate while explicit reads remain committed");

    s = solid_model::initial(); solid_model::stage(s, q, 3, observe);
    assert(flushes == 1 && solid_model::read(s, 0) == 7);
    solid_model::commit(s, q);
    assert(solid_model::read(s, 0) == 8 && solid_model::read(s, 2) == 7 && solid_model::read(s, 4) == 14);
    print("PASS native explicit flush publishes before subsequent statements");

    s = solid_model::initial(); solid_model::stage(s, q, 1, solid_model::commit);
    solid_model::stage(s, q, 4, solid_model::commit);
    assert(q.mask == 0 && solid_model::commit(s, q) == 0 && solid_model::read(s, 0) == 0);
    print("PASS native restoring the committed value cancels queued writes");

    solid_model::stage(s, q, 7, solid_model::commit); solid_model::commit(s, q);
    assert(solid_model::read(s, 0) == 1 && solid_model::read(s, 6) == 10);
    solid_model::stage(s, q, 8, solid_model::commit); solid_model::commit(s, q);
    assert(solid_model::read(s, 7) == 2 && solid_model::read(s, 2) == 0 && solid_model::read(s, 3) == 2);
    print("PASS native RHS reads and functional updater parameters have distinct views");

    solid_model::stage(s, q, 1, solid_model::commit); s.active = 0;
    assert(solid_model::commit(s, q) == 0 && q.mask == 0 && solid_model::read(s, 0) == 1);
    print("PASS native inactive state rejects pending commits");
}
