namespace solid_server;
import std;
import os;
import base64;
import solid_model from "../../build/solid_app";
import shipping_model from "../../build/solid_examples/shipping";
import cart_model from "../../build/solid_examples/cart";
import props_model from "../../build/solid_examples/props";
import stores_model from "../../build/solid_examples/stores";
import callbacks_model from "../../build/solid_examples/callbacks";
import flush_model from "../../build/solid_examples/flush";
import checkbox_model from "../../build/solid_examples/checkbox";
import bool_callbacks_model from "../../build/solid_examples/bool-callbacks";
import keyed_model from "../../build/keyed_users";

extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
var wasm:                u8[>..] = [];
var bridge:              u8[>..] = [];
var shipping_wasm:       u8[>..] = [];
var cart_wasm:           u8[>..] = [];
var props_wasm:          u8[>..] = [];
var stores_wasm:         u8[>..] = [];
var callbacks_wasm:      u8[>..] = [];
var flush_wasm:          u8[>..] = [];
var checkbox_wasm:       u8[>..] = [];
var bool_callbacks_wasm: u8[>..] = [];
var keyed_wasm:          u8[>..] = [];
fn load_assets() {
    assert(read_file("build/public/solid.wasm", wasm));
    assert(read_file("packages/browser/solid-bridge.js", bridge));
    assert(read_file("build/public/solid-shipping.wasm", shipping_wasm));
    assert(read_file("build/public/solid-cart.wasm", cart_wasm));
    assert(read_file("build/public/solid-props.wasm", props_wasm));
    assert(read_file("build/public/solid-stores.wasm", stores_wasm));
    assert(read_file("build/public/solid-callbacks.wasm", callbacks_wasm));
    assert(read_file("build/public/solid-flush.wasm", flush_wasm));
    assert(read_file("build/public/solid-checkbox.wasm", checkbox_wasm));
    assert(read_file("build/public/solid-bool-callbacks.wasm", bool_callbacks_wasm));
    assert(read_file("build/public/solid-keyed.wasm", keyed_wasm));
}
fn begin(out: u8[>..]&) {
    out.append("""<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Solid 2.0 to GSX examples</title><link rel="stylesheet" href="/customer.css"><main><header><a href="/solid/examples">GSX EXAMPLES</a><span id="solid-boot">Server rendered</span></header><div id="solid-view">""");
}
fn end(out: u8[>..]&, image: const u8[:], path: const u8[:]) {
    out.append("""</div><label>Notes<input id="solid-note" value="Preserved across activation"></label><button id="solid-dispose">Dispose app</button><footer>Adapted from Solid 2.0 documentation. Computation executes in Goose.</footer></main><script id="solid-state" type="application/octet-stream" data-wasm=""");
    out.push('"'); out.append(path);
    out.append("\">"); base64::encode(out, image);
    out.append("</script><script type=\"module\" src=\"/solid-bridge.js\"></script></html>");
}
fn handle(id: i64, path: const u8[:]) -> bool {
    if path == "/solid.wasm" { r_reply_type(id, 200, 3, wasm); return true; }
    if path == "/solid-bridge.js" { r_reply_type(id, 200, 2, bridge); return true; }
    if path == "/solid-shipping.wasm" { r_reply_type(id, 200, 3, shipping_wasm); return true; }
    if path == "/solid-cart.wasm" { r_reply_type(id, 200, 3, cart_wasm); return true; }
    if path == "/solid-props.wasm" { r_reply_type(id, 200, 3, props_wasm); return true; }
    if path == "/solid-stores.wasm" { r_reply_type(id, 200, 3, stores_wasm); return true; }
    if path == "/solid-callbacks.wasm" { r_reply_type(id, 200, 3, callbacks_wasm); return true; }
    if path == "/solid-flush.wasm" { r_reply_type(id, 200, 3, flush_wasm); return true; }
    if path == "/solid-checkbox.wasm" { r_reply_type(id, 200, 3, checkbox_wasm); return true; }
    if path == "/solid-bool-callbacks.wasm" { r_reply_type(id, 200, 3, bool_callbacks_wasm); return true; }
    if path == "/solid/examples/bool-callbacks" {
        let image: bool_callbacks_model::State[1] = [bool_callbacks_model::initial()];
        var out: u8[>..] = []; begin(out); bool_callbacks_model::html(out, image[0]); end(out, image.to_bytes(), "/solid-bool-callbacks.wasm");
        r_reply_type(id, 200, 1, out); return true;
    }
    if path == "/solid-keyed.wasm" { r_reply_type(id, 200, 3, keyed_wasm); return true; }
    if path == "/solid/examples/keyed" {
        let image: keyed_model::State[1] = [keyed_model::initial()];
        var out: u8[>..] = []; begin(out); keyed_model::html(out, image[0]); end(out, image.to_bytes(), "/solid-keyed.wasm");
        r_reply_type(id, 200, 1, out); return true;
    }
    if path == "/solid/examples" {
        r_reply_type(id, 200, 1, """<!doctype html><html lang="en"><meta charset="utf-8"><title>GSX examples</title><link rel="stylesheet" href="/customer.css"><main><h1>Solid 2.0 examples, in GSX</h1><ul><li><a href="/solid/examples/shipping">Shipping estimate</a></li><li><a href="/solid/examples/cart">Derived cart and discount</a></li><li><a href="/solid/examples/props">Live component props</a></li><li><a href="/solid/examples/keyed">Keyed records and retained row state</a></li><li><a href="/solid">Original counters</a></li></ul></main></html>"""); return true;
    }
    if path == "/solid/examples/shipping" {
        let image: shipping_model::State[1] = [shipping_model::initial()];
        var out: u8[>..] = []; begin(out); shipping_model::html(out, image[0]); end(out, image.to_bytes(), "/solid-shipping.wasm");
        r_reply_type(id, 200, 1, out); return true;
    }
    if path == "/solid/examples/cart" {
        let image: cart_model::State[1] = [cart_model::initial()];
        var out: u8[>..] = []; begin(out); cart_model::html(out, image[0]); end(out, image.to_bytes(), "/solid-cart.wasm");
        r_reply_type(id, 200, 1, out); return true;
    }
    if path == "/solid/examples/props" {
        let image: props_model::State[1] = [props_model::initial()];
        var out: u8[>..] = []; begin(out); props_model::html(out, image[0]); end(out, image.to_bytes(), "/solid-props.wasm");
        r_reply_type(id, 200, 1, out); return true;
    }
    if path == "/solid/examples/stores" {
        let image: stores_model::State[1] = [stores_model::initial()];
        var out: u8[>..] = []; begin(out); stores_model::html(out, image[0]); end(out, image.to_bytes(), "/solid-stores.wasm");
        r_reply_type(id, 200, 1, out); return true;
    }
    if path == "/solid/examples/callbacks" {
        let image: callbacks_model::State[1] = [callbacks_model::initial()];
        var out: u8[>..] = []; begin(out); callbacks_model::html(out, image[0]); end(out, image.to_bytes(), "/solid-callbacks.wasm");
        r_reply_type(id, 200, 1, out); return true;
    }
    if path == "/solid/examples/flush" {
        let image: flush_model::State[1] = [flush_model::initial()];
        var out: u8[>..] = []; begin(out); flush_model::html(out, image[0]); end(out, image.to_bytes(), "/solid-flush.wasm");
        r_reply_type(id, 200, 1, out); return true;
    }
    if path == "/solid/examples/checkbox" {
        let image: checkbox_model::State[1] = [checkbox_model::initial()];
        var out: u8[>..] = []; begin(out); checkbox_model::html(out, image[0]); end(out, image.to_bytes(), "/solid-checkbox.wasm");
        r_reply_type(id, 200, 1, out); return true;
    }
    if path != "/solid" { return false; }
    let images: solid_model::State[1] = [solid_model::initial()];
    var html: u8[>..] = [];
    html.append("""<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Goose Solid-style language prototype</title><link rel="stylesheet" href="/customer.css"><main><header><span>GOOSE / GENERATED COMPONENTS</span><span id="solid-boot">Server rendered</span></header><div id="solid-view">""");
    solid_model::html(html, images[0]);
    html.append("""</div><p><label>Notes<input id="solid-note" value="Preserved across activation"></label></p><button id="solid-dispose">Dispose app</button><footer>GSX → generated Goose → native / Wasm. Signals and derived values execute in Goose.</footer></main><script id="solid-state" type="application/octet-stream">""");
    base64::encode(html, images.to_bytes());
    html.append("</script><script type=\"module\" src=\"/solid-bridge.js\"></script></html>");
    r_reply_type(id, 200, 1, html);
    return true;
}
