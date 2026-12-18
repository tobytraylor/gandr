namespace graph_server;
import std;
import os;
import base64;
import graph;
import customer_graph;

extern fn r_timer(id: i64, token: i32, delay_ms: i64) -> bool;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
var ids:       i64[8192];
var kinds:     i32[8192];
var selected:  i32[8192];
var subtotals: i64[8192];
var models:    customer_graph::Model[8192];
var probes:    customer_graph::Probe[8192];
var wasm:      u8[>..] = [];
var bridge:    u8[>..] = [];
fn load_assets() {
    assert(read_file("build/public/graph.wasm", wasm));
    assert(read_file("packages/browser/graph-bridge.js", bridge));
}
fn escaped(out: u8[>..]&, text: const u8[:]) {
    for c in text {
        if c == '&' { out.append("&amp;"); }
        else if c == '<' { out.append("&lt;"); }
        else if c == '>' { out.append("&gt;"); }
        else if c == '"' { out.append("&quot;"); }
        else { out.push(c); }
    }
}
fn render(out: u8[>..]&, m: const customer_graph::Model&, p: const customer_graph::Probe&) {
    let images: customer_graph::Snapshot[1] = [customer_graph::Snapshot { view: m.visible, probe: p.value }];
    let v:      const customer_graph::View& = m.visible;
    out.append("""<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Goose async graph</title><link rel="stylesheet" href="/customer.css"><main><header><span>GOOSE / ASYNC GRAPH</span><span id="graph-boot">Server rendered</span></header><h1>Async values flow downstream.</h1><p>Profile and orders start together. Orders produce a subtotal, which starts a quote. One boundary publishes the complete result.</p><section id="graph-view"><div class="controls"><label>Customer<select id="graph-selection"><option value="1">Ada &amp; Co</option><option value="2">Grace &lt;Labs&gt;</option><option value="3">Unavailable account</option></select></label><button id="graph-refresh">Refresh / retry</button><button id="graph-remove">Remove customer component</button></div><p id="graph-pending" role="status">Up to date</p><p id="graph-error" role="alert"></p><h2 id="graph-name">""");
    escaped(out, v.profile.name[..v.profile.name_len]);
    format(out, "</h2><dl><dt>Customer</dt><dd id=\"graph-id\">", v.selected,
        "</dd><dt>Subtotal (cents)</dt><dd id=\"graph-subtotal\">", v.subtotal,
        "</dd><dt>Quote fee</dt><dd id=\"graph-fee\">", v.quote.fee,
        "</dd><dt>Grand total</dt><dd id=\"graph-grand\">", v.grand, "</dd></dl></section>");
    out.append("""<section id="probe-view"><h2>Independent resource</h2><p>Its task has a separate scope. Refreshing or removing the customer component leaves this task alone.</p><p id="graph-probe">Background value: """);
    format(out, p.value);
    out.append("""</p><button id="graph-probe-start">Start background task</button><button id="graph-probe-remove">Remove background component</button></section><label>Notes<input id="graph-note" value="Preserved across activation"></label><footer>Plain Goose · Explicit graph dependencies · Native and Wasm</footer></main><script id="graph-state" type="application/octet-stream">""");
    base64::encode(out, bytes_of(images));
    out.append("</script><script type=\"module\" src=\"/graph-bridge.js\"></script></html>");
}
fn respond(id: i64) {
    let slot = id % 8192;
    if models[slot].graph.pending || probes[slot].graph.pending { return; }
    if kinds[slot] == 4 {
        if probes[slot].graph.error != 0 || probes[slot].value != 9 || models[slot].graph.active { r_reply_type(id, 502, 0, "scope isolation failed"); }
        else { r_reply_type(id, 200, 6, "{\"probe\":9,\"main_active\":false}"); }
        return;
    }
    if models[slot].graph.error != 0 || probes[slot].graph.error != 0 { r_reply_type(id, 502, 0, "Graph failed"); return; }
    var html: u8[>..] = [];
    render(html, models[slot], probes[slot]);
    r_reply_type(id, 200, 1, html);
}
fn handle(id: i64, path: const u8[:]) -> bool {
    if path == "/graph.wasm" { r_reply_type(id, 200, 3, wasm); return true; }
    if path == "/graph-bridge.js" { r_reply_type(id, 200, 2, bridge); return true; }
    let slot = id % 8192;
    if path == "/graph-customers" || path == "/graph-scope-dispose" {
        ids[slot] = id; kinds[slot] = if path == "/graph-customers" { 1 } else { 4 };
        models[slot] = customer_graph::Model {};
        probes[slot] = customer_graph::Probe {};
        customer_graph::select(models[slot], 1, true);
        customer_graph::probe_start(probes[slot]);
        if kinds[slot] == 4 { graph::dispose(models[slot].graph); }
        respond(id);
        return true;
    }
    if path == "/graph-api/probe" {
        ids[slot] = id; kinds[slot] = 2;
        if !r_timer(id, 0, 400) { r_reply_type(id, 503, 0, "capacity"); }
        return true;
    }
    if starts_with(path, "/graph-api/quote/") {
        let suffix = path[17..];
        let slash = find(suffix, "/");
        if slash < 0 { r_reply_type(id, 400, 0, "invalid quote"); return true; }
        let n, ok = parse_int(suffix[..slash]);
        let total, total_ok = parse_int(suffix[slash + 1..]);
        if !ok || n < 1 || n > 4 || !total_ok || total < 0 || total > 4000000000 { r_reply_type(id, 400, 0, "invalid quote"); return true; }
        ids[slot] = id; kinds[slot] = 3; selected[slot] = n as i32; subtotals[slot] = total;
        if !r_timer(id, 0, 80) { r_reply_type(id, 503, 0, "capacity"); }
        return true;
    }
    return false;
}
fn complete(id: i64, token: i32, status: i32, body: const u8[:]) -> bool {
    let slot = id % 8192;
    if ids[slot] != id { return false; }
    if kinds[slot] == 1 || kinds[slot] == 4 {
        let scope = token / 134217728;
        let rest = token % 134217728;
        if scope == 1 { customer_graph::receive(models[slot], scope, rest / 8, rest % 8, status, body); }
        else if scope == 2 { customer_graph::probe_receive(probes[slot], scope, rest / 8, rest % 8, status, body); }
        respond(id);
    } else if kinds[slot] == 2 { r_reply_type(id, 200, 0, "9"); }
    else {
        var json: u8[>..] = [];
        format(json, "{\"id\":", selected[slot], ",\"subtotal\":", subtotals[slot], ",\"fee\":", if subtotals[slot] >= 4000 { 100 } else { 250 }, "}");
        r_reply_type(id, 200, 6, json);
    }
    return true;
}
fn closed(id: i64) {
    let slot = id % 8192;
    if ids[slot] != id { return; }
    if kinds[slot] == 1 || kinds[slot] == 4 { graph::dispose(models[slot].graph); graph::dispose(probes[slot].graph); }
    ids[slot] = 0;
    models[slot] = customer_graph::Model {};
    probes[slot] = customer_graph::Probe {};
}
