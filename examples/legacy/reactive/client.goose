import std;
import customer;

extern fn host_copy_snapshot(destination: customer::Snapshot&, size: i64) -> bool;
extern fn host_body(out: u8[>..]&);
extern fn host_text(selector: const u8[:], text: const u8[:]);
extern fn host_remove(selector: const u8[:]);

var model = customer::Model {};
var image: customer::Snapshot[1] = [customer::Snapshot {}];
var resumed = false;

fn render() {
    if !model.data.active { return; }
    var text: u8[>..] = [];
    if model.data.pending { format(text, "Loading customer ", model.selected, "; showing last successful result."); }
    else { text.append("Up to date"); }
    host_text("#customer-pending", text);
    text.clear();
    if model.data.error != 0 { format(text, "Refresh failed (", model.data.error, "). Previous data retained. Retry or choose another customer."); }
    host_text("#customer-error", text);
    if model.data.has_value {
        let p: const customer::Profile& = model.data.first;
        host_text("#customer-name", p.name[..p.name_len]);
        text.clear(); format(text, p.id); host_text("#customer-id", text);
        text.clear(); format(text, model.data.second.count); host_text("#customer-order-count", text);
        text.clear(); format(text, customer::total(model)); host_text("#customer-total", text);
    }
}

export fn resume() -> bool {
    if resumed { return false; }
    if !host_copy_snapshot(image[0], bytes_of(image).len) || !customer::restore(model, image[0]) { return false; }
    resumed = true;
    // Completed data is seeded, not loaded or rendered on the client.
    return true;
}
export fn select(id: i32) -> bool {
    if !resumed { return false; }
    let changed = customer::select(model, id);
    if changed { render(); }
    return changed;
}
export fn refresh() -> bool {
    if !resumed { return false; }
    let changed = customer::select(model, model.selected, true);
    if changed { render(); }
    return changed;
}
export fn task_completed(generation: i32, slot: i32, status: i32) {
    if !resumed { return; }
    var body: u8[>..] = [];
    host_body(body);
    if customer::receive(model, generation, slot, status, body) { render(); }
}
export fn dispose() {
    if !resumed || !model.data.active { return; }
    customer::dispose(model);
    host_remove("#customer-view");
}
export fn current_selection() -> i32 { model.selected }
export fn committed_customer() -> i32 { model.data.first.id }
export fn total() -> i64 { customer::total(model) }
export fn pending() -> bool { model.data.pending }
export fn error() -> i32 { model.data.error }
export fn active() -> bool { model.data.active }
export fn generation() -> i32 { model.data.generation }
export fn snapshot_size() -> i64 { bytes_of(image).len }
fn main() {}
