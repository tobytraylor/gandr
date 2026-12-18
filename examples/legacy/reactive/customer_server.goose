namespace customer_server;
import std;
import os;
import base64;
import customer;
import graph_server;

extern fn r_timer(id: i64, token: i32, delay_ms: i64) -> bool;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;

var models:    customer::Model[8192];
var ids:       i64[8192];
var kinds:     i32[8192];
var customers: i32[8192];
var wasm:      u8[>..] = [];
var bridge:    u8[>..] = [];
var css:       u8[>..] = [];
var runtime:   u8[>..] = [];
var memory:    u8[>..] = [];
var floats:    u8[>..] = [];
var math:      u8[>..] = [];

fn load_assets() {
    // Startup only. No filesystem operations occur on the running reactor.
    assert(read_file("build/public/customer.wasm", wasm));
    assert(read_file("packages/browser/customer-bridge.js", bridge));
    assert(read_file("examples/interop/public/customer.css", css));
    assert(read_file("packages/browser/vendor/runtime.js", runtime));
    assert(read_file("packages/browser/vendor/memory.js", memory));
    assert(read_file("packages/browser/vendor/float.js", floats));
    assert(read_file("packages/browser/vendor/math.js", math));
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

fn render(out: u8[>..]&, m: const customer::Model&) {
    let snapshots: customer::Snapshot[1] = [customer::snapshot(m)];
    out.append("""<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Goose reactive customers</title><link rel="stylesheet" href="/customer.css"><main><header><span>GOOSE / ASYNC RESOURCE</span><span id="customer-boot">Server rendered</span></header><h1>One selection. Two reads.</h1><p>Native Goose loaded this view. Wasm resumes it, then refreshes profile and orders together.</p><section id="customer-view"><div class="controls"><label>Customer <select id="customer-selection">""");
    for id in 3 {
        format(out, "<option value=\"", id + 1, "\"", if m.selected == id + 1 { " selected" } else { "" }, ">");
        out.append(if id == 0 { "Ada &amp; Co" } else if id == 1 { "Grace &lt;Labs&gt;" } else { "Unavailable account" });
        out.append("</option>");
    }
    out.append("""</select></label><button id="customer-refresh">Refresh / retry</button><button id="customer-remove">Remove component</button></div><p id="customer-pending" role="status">Up to date</p><p id="customer-error" role="alert"></p><article id="customer-result"><h2 id="customer-name">""");
    escaped(out, m.data.first.name[..m.data.first.name_len]);
    format(out, "</h2><dl><dt>Customer ID</dt><dd id=\"customer-id\">", m.data.first.id,
        "</dd><dt>Orders</dt><dd id=\"customer-order-count\">", m.data.second.count,
        "</dd><dt>Order total (cents)</dt><dd id=\"customer-total\">", customer::total(m), "</dd></dl></article></section>");
    out.append("""<p class="note">Refresh retains the last successful view. Profile and orders commit together; superseded work is cancelled. Removing the component disposes its tasks.</p><label>Notes <input id="customer-note" value="Keep this input while Wasm loads"></label><footer>Application logic: plain Goose · Native server + Wasm client</footer></main><script id="customer-state" type="application/octet-stream">""");
    base64::encode(out, bytes_of(snapshots));
    out.append("</script><script type=\"module\" src=\"/customer-bridge.js\"></script></html>");
}

fn respond_page(id: i64) {
    let slot = id % 8192;
    if models[slot].data.pending { return; }
    if models[slot].data.error != 0 {
        r_reply_type(id, 502, 0, "Customer data unavailable");
        return;
    }
    var html: u8[>..] = [];
    render(html, models[slot]);
    r_reply_type(id, 200, 1, html);
}

fn handle(id: i64, path: const u8[:]) -> bool {
    if path == "/customer.wasm" { r_reply_type(id, 200, 3, wasm); return true; }
    if path == "/customer-bridge.js" { r_reply_type(id, 200, 2, bridge); return true; }
    if path == "/customer.css" { r_reply_type(id, 200, 4, css); return true; }
    if path == "/vendor/runtime.js" { r_reply_type(id, 200, 2, runtime); return true; }
    if path == "/vendor/memory.js" { r_reply_type(id, 200, 2, memory); return true; }
    if path == "/vendor/float.js" { r_reply_type(id, 200, 2, floats); return true; }
    if path == "/vendor/math.js" { r_reply_type(id, 200, 2, math); return true; }
    let slot = id % 8192;
    if path == "/customers" || path == "/customers/1" || path == "/customers/2" || path == "/customers/3" {
        ids[slot] = id; kinds[slot] = 1;
        models[slot] = customer::Model {};
        let selected: i32 = if path == "/customers/2" { 2 } else if path == "/customers/3" { 3 } else { 1 };
        customer::select(models[slot], selected, true);
        respond_page(id);
        return true;
    }
    let profile = starts_with(path, "/customer-api/profile/");
    let orders = starts_with(path, "/customer-api/orders/");
    if profile || orders {
        let prefix = if profile { "/customer-api/profile/" } else { "/customer-api/orders/" };
        let n, ok = parse_int(path[prefix.len..]);
        if !ok || n < 1 || n > 4 { r_reply_type(id, 404, 0, "unknown customer"); return true; }
        ids[slot] = id; kinds[slot] = if profile { 2 } else { 3 }; customers[slot] = n as i32;
        let delay: i64 = if n == 1 { if profile { 300 } else { 500 } } else if profile { 60 } else { 100 };
        if !r_timer(id, 0, delay) { r_reply_type(id, 503, 0, "timer capacity"); }
        return true;
    }
    return false;
}

fn complete(id: i64, token: i32, status: i32, body: const u8[:]) -> bool {
    let slot = id % 8192;
    if ids[slot] != id { return false; }
    if kinds[slot] == 1 {
        customer::receive(models[slot], token / 2, token % 2, status, body);
        respond_page(id);
    } else {
        let n = customers[slot];
        var json: u8[>..] = [];
        if kinds[slot] == 2 {
            format(json, "{\"id\":", n, ",\"name\":\"", if n == 1 { "Ada & Co" } else if n == 2 { "Grace <Labs>" } else { "Unknown" }, "\"}");
        } else {
            if n == 3 { r_reply_type(id, 500, 0, "orders unavailable"); return true; }
            if n == 4 { r_reply_type(id, 200, 6, "{\"id\":4,\"count\":\"invalid\"}"); return true; }
            format(json, "{\"id\":", n, if n == 1 { ",\"count\":2,\"amount0\":1250,\"amount1\":2750}" }
                else { ",\"count\":3,\"amount0\":500,\"amount1\":1500,\"amount2\":2500}" });
        }
        r_reply_type(id, 200, 6, json);
    }
    return true;
}

fn closed(id: i64) {
    let slot = id % 8192;
    if ids[slot] != id { return; }
    if kinds[slot] == 1 { customer::dispose(models[slot]); }
    ids[slot] = 0;
    models[slot] = customer::Model {};
}
