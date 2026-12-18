import std;
import graph;
import customer_graph;

extern fn host_copy_snapshot(destination: customer_graph::Snapshot&, size: i64) -> bool;
extern fn host_body(out: u8[>..]&);
extern fn host_text(selector: const u8[:], text: const u8[:]);
extern fn host_remove(selector: const u8[:]);
var model = customer_graph::Model {};
var probe = customer_graph::Probe {};
var image: customer_graph::Snapshot[1] = [customer_graph::Snapshot {}];
var resumed = false;

fn render() {
    var text: u8[>..] = [];
    if model.graph.active {
        if model.graph.pending { text.append("Refreshing graph; previous view retained"); }
        else { text.append("Up to date"); }
        host_text("#graph-pending", text);
        text.clear();
        if model.graph.error != 0 { format(text, "Graph failed (", model.graph.error, "). Previous view retained."); }
        host_text("#graph-error", text);
        if model.has_value {
            let v: const customer_graph::View& = model.visible;
            host_text("#graph-name", v.profile.name[..v.profile.name_len]);
            text.clear(); format(text, v.selected); host_text("#graph-id", text);
            text.clear(); format(text, v.subtotal); host_text("#graph-subtotal", text);
            text.clear(); format(text, v.quote.fee); host_text("#graph-fee", text);
            text.clear(); format(text, v.grand); host_text("#graph-grand", text);
        }
    }
    if probe.graph.active {
        text.clear();
        if probe.graph.pending { text.append("Background pending"); }
        else if probe.graph.error != 0 { format(text, "Background error ", probe.graph.error); }
        else { format(text, "Background value: ", probe.value); }
        host_text("#graph-probe", text);
    }
}
export fn resume() -> bool {
    if resumed || !host_copy_snapshot(image[0], bytes_of(image).len) { return false; }
    if image[0].magic != 0x47414731 || image[0].version != 1 || !customer_graph::valid(image[0].view) ||
        (image[0].probe != 7 && image[0].probe != 9) { return false; }
    model.selected = image[0].view.selected;
    model.visible = image[0].view;
    model.has_value = true;
    probe.value = image[0].probe;
    resumed = true;
    return true;
}
export fn select(id: i32) -> bool {
    if !resumed { return false; }
    let changed = customer_graph::select(model, id);
    if changed { render(); }
    return changed;
}
export fn refresh() -> bool {
    if !resumed { return false; }
    let changed = customer_graph::select(model, model.selected, true);
    if changed { render(); }
    return changed;
}
export fn start_probe() -> bool {
    if !resumed { return false; }
    let changed = customer_graph::probe_start(probe);
    if changed { render(); }
    return changed;
}
export fn graph_completed(scope: i32, epoch: i32, node: i32, status: i32) {
    if !resumed { return; }
    var body: u8[>..] = [];
    host_body(body);
    var changed = false;
    if scope == 1 { changed = customer_graph::receive(model, scope, epoch, node, status, body); }
    else if scope == 2 { changed = customer_graph::probe_receive(probe, scope, epoch, node, status, body); }
    if changed { render(); }
}
export fn dispose_main() {
    if !resumed || !model.graph.active { return; }
    graph::dispose(model.graph);
    host_remove("#graph-view");
}
export fn dispose_probe() {
    if !resumed || !probe.graph.active { return; }
    graph::dispose(probe.graph);
    host_remove("#probe-view");
}
export fn pending() -> bool { model.graph.pending }
export fn probe_pending() -> bool { probe.graph.pending }
export fn probe_value() -> i64 { probe.value }
export fn active() -> bool { model.graph.active }
export fn error() -> i32 { model.graph.error }
export fn committed_customer() -> i32 { model.visible.selected }
export fn grand_total() -> i64 { model.visible.grand }
export fn epoch() -> i32 { model.graph.epoch }
export fn node_state(node: i32) -> i32 { if node < 0 || node >= model.graph.count { return -1; } return model.graph.nodes[node].state; }
export fn snapshot_size() -> i64 { bytes_of(image).len }
fn main() {}
