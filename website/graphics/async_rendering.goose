// Port of the private Graphics Experiments async rendering study.
// The selected Gandr website use retains the separate graphics notice.
import std;
import scene_panels from "./scene_panels";
import math;

extern fn svg_node(parent: i32, kind: const u8[:], text: const u8[:]) -> i32;
extern fn svg_attr(id: i32, name: const u8[:], value: const u8[:]);
extern fn svg_clear();

const READY = "#93d7bf";
const WAITING = "#dfa878";
const PATCH = "#8dbed9";
const PANEL = "#101a1c";
const LINE = "#2b4140";
const NATURAL:    i32 = 0;
const SEQUENTIAL: i32 = 1;
const TOGETHER:   i32 = 2;

struct Component {
    parent: i32 = -1, depth: i32 = 0, extent: f64,
    first:  f64 = 0.0, second: f64 = 0.0,
}
var components: Component[20] = [
    Component { extent: 1.0 },
    Component { parent: 0, depth: 1, extent: 0.75 },
    Component { parent: 0, depth: 1, extent: 0.95 },
    Component { parent: 2, depth: 2, extent: 0.88, first: 2.8, second: 6.0 },
    Component { parent: 2, depth: 2, extent: 0.82, first: 8.3 },
    Component { parent: 2, depth: 2, extent: 0.94, first: 1.8, second: 3.4 },
    Component { parent: 0, depth: 1, extent: 0.90 },
    Component { parent: 6, depth: 2, extent: 0.70 },
    Component { parent: 6, depth: 2, extent: 0.95, first: 5.1 },
    Component { parent: 6, depth: 2, extent: 1.0 },
    Component { parent: 9, depth: 3, extent: 0.88 },
    Component { parent: 9, depth: 3, extent: 0.76 },
    Component { parent: 9, depth: 3, extent: 0.94, first: 7.4 },
    Component { parent: 9, depth: 3, extent: 0.86 },
    Component { parent: 9, depth: 3, extent: 0.68 },
    Component { parent: 9, depth: 3, extent: 0.90, first: 9.5 },
    Component { parent: 9, depth: 3, extent: 0.94 },
    Component { parent: 9, depth: 3, extent: 0.82 },
    Component { parent: 9, depth: 3, extent: 0.92, first: 10.1 },
    Component { parent: 0, depth: 1, extent: 0.66 },
];
struct Timing {
    ready:    f64, visit: f64, emit: f64, initial: f64, patch: f64,
    received: f64, reveal: f64, deferred: bool,
}
var timeline: Timing[20];
var order = NATURAL;
var phase = 0.0;
var paused = false;
var last_time = -1.0;
var last_frame = -1.0;
var mobile = false;
var initialized = false;

fn rebuild_timeline() {
    var next = 0.2;
    for component, i in components {
        let returned = max(component.first, component.second);
        let ready = if returned > 0.0 { returned + 0.22 } else { 0.0 };
        // All regions share one absolute deadline.
        let emit = max(next, min(ready, 2.1));
        let deferred = ready > emit;
        let initial = emit + 0.6;
        let patch = if deferred { max(ready, initial + 0.1) } else { 0.0 };
        let received = if deferred { patch + 0.6 } else { initial };
        timeline[i] = Timing { ready: ready, visit: next, emit: emit, initial: initial,
                               patch: patch, received: received, reveal: received + 0.16, deferred: deferred };
        next = emit + 0.38;
    }
    if order == TOGETHER {
        let reveal = max(timeline[3].reveal, max(timeline[4].reveal, timeline[5].reveal));
        for i in 3..6 { timeline[i].reveal = reveal; }
    } else if order == SEQUENTIAL {
        for i in 4..6 { timeline[i].reveal = max(timeline[i - 1].reveal, timeline[i].reveal); }
    }
}
fn smooth(progress: f64) -> f64 {
    let p = min(1.0, max(0.0, progress));
    return p * p * (3.0 - 2.0 * p);
}
fn ease_out(progress: f64) -> f64 { let remaining = 1.0 - progress; return 1.0 - remaining * remaining * remaining; }
fn mix(from: f64, to: f64, fraction: f64) -> f64 { return from + (to - from) * fraction; }

struct Box { x: f64, y: f64, w: f64, h: f64 }
struct Bar { x: f64, y: f64, w: f64 }
struct Flight { node: i32, full: i32, hollow: i32 }
struct RequestMark { group: i32, dot: i32, data: i32 }
struct Row {
    tree:           Bar, network: Bar, tree_ink: i32, tree_holes: i32[2],
    network_group:  i32, network_ink: i32, network_slot: i32,
    initial_flight: Flight, patch_flight: Flight, requests: RequestMark[2],
    browser_group:  i32 = 0, browser_slot: i32 = 0,
}
var rows:    Row[20];
var browser: Box;
var network: Box;
var tree:    Box;
var port:    f64;
var world:   i32;
var cursor:  i32;

fn group(parent: i32) -> i32 { return svg_node(parent, "g", ""); }
fn number_attr(id: i32, name: const u8[:], value: f64) { svg_attr(id, name, str(value)); }
fn translate(id: i32, x: f64, y: f64) { svg_attr(id, "transform", str("translate(", x, " ", y, ")")); }
fn opacity(id: i32, value: f64) { number_attr(id, "opacity", value); }
fn show(id: i32, shown: bool) { svg_attr(id, "display", if shown { "inline" } else { "none" }); }
fn rect(parent: i32, x: f64, y: f64, w: f64, h: f64, fill: const u8[:], radius: f64) -> i32 {
    let id = svg_node(parent, "rect", "");
    number_attr(id, "x", x); number_attr(id, "y", y);
    number_attr(id, "width", w); number_attr(id, "height", h);
    number_attr(id, "rx", radius); svg_attr(id, "fill", fill); return id;
}
fn path(parent: i32, data: const u8[:], stroke: const u8[:], width: f64 = 1.0) -> i32 {
    let id = svg_node(parent, "path", "");
    svg_attr(id, "d", data); svg_attr(id, "stroke", stroke);
    number_attr(id, "stroke-width", width); svg_attr(id, "fill", "none"); return id;
}
fn label(parent: i32, x: f64, y: f64, title: const u8[:], size: f64, color: const u8[:]) -> i32 {
    let id = svg_node(parent, "text", title);
    number_attr(id, "x", x); number_attr(id, "y", y); number_attr(id, "font-size", size);
    svg_attr(id, "fill", color); svg_attr(id, "font-family", "ui-monospace,monospace"); return id;
}
fn panel(box: Box, title: const u8[:]) {
    let id = rect(world, box.x, box.y, box.w, box.h, PANEL, 5.0);
    svg_attr(id, "stroke", LINE);
    label(world, box.x + 18.0, box.y + 24.0, title, if mobile { 18.0 } else { 12.0 }, "#a7bbb3");
    path(world, str("M", box.x + 14.0, " ", box.y + 36.0, "H", box.x + box.w - 14.0), LINE);
}
fn y_gap(box: Box) -> f64 { return (box.h - 110.0) / 19.0; }
fn coordinates(box: Box, i: i64, component: Component) -> Bar {
    let indent = (component.depth as f64) * 15.0;
    return Bar { x: box.x + 20.0 + indent, y: box.y + 66.0 + i * y_gap(box),
                 w: (box.w - 40.0 - indent) * component.extent };
}
fn component_kind(i: i64) -> const u8[:] {
    if i == 6 { return "section"; }
    if i == 7 { return "toolbar"; }
    if i == 8 { return "chart"; }
    if i == 9 { return "list"; }
    if i >= 10 && i < 19 { return "list-item"; }
    return "component";
}
fn count_requests(component: Component) -> i64 {
    return if component.second > 0.0 { 2 } else if component.first > 0.0 { 1 } else { 0 };
}
fn gap_width(bar: Bar) -> f64 { return min(23.0, bar.w * 0.14); }
fn gap_x(bar: Bar, count: i64, index: i64) -> f64 {
    return bar.w * (index + 1) / (count + 1) - gap_width(bar) * 0.5;
}
fn flight(i: i64, width: f64, patch: bool) -> Flight {
    let node = group(world); svg_attr(node, "data-copy", str(i)); show(node, false);
    let full = path(node, str("M0 0h", width), if patch { PATCH } else { READY }, 12.0);
    let hollow = rect(node, 0.0, -7.0, width, 14.0, PANEL, 2.0);
    svg_attr(hollow, "stroke", WAITING); svg_attr(hollow, "stroke-width", "1.4");
    return Flight { node: node, full: full, hollow: hollow };
}
fn build_row(i: i64, component: Component) {
    let a = coordinates(tree, i, component);
    let b = coordinates(network, i, component);
    let row = group(world); translate(row, a.x, a.y);
    svg_attr(row, "data-component", str(i)); svg_attr(row, "data-depth", str(component.depth));
    svg_attr(row, "data-parent-component", str(component.parent)); svg_attr(row, "data-component-role", component_kind(i));
    let count = count_requests(component);
    var shapes: u8[>..] = []; var x = 0.0;
    for index in count {
        let start = gap_x(a, count, index);
        format(shapes, "M", x, " 0h", start - x, " "); x = start + gap_width(a);
    }
    format(shapes, "M", x, " 0h", a.w - x);
    let ink = path(row, shapes, WAITING, 12.0); svg_attr(ink, "data-component-bar", "");
    var holes: i32[2] = [0; 2];
    for index in count {
        let hole = rect(row, gap_x(a, count, index), -6.0, gap_width(a), 12.0, PANEL, 1.0);
        svg_attr(hole, "stroke", "#677d70"); svg_attr(hole, "data-async-gap", str(index)); holes[index] = hole;
    }
    if component.depth > 0 {
        let height = min(14.0, y_gap(tree) * 0.7);
        path(world, str("M", a.x - 9.0, " ", a.y - height, "v", height, "h5"), "#31443d");
    }
    let stream = group(world); translate(stream, b.x, b.y); svg_attr(stream, "data-stream-row", str(i));
    let slot = rect(stream, 0.0, -7.0, b.w, 14.0, "none", 2.0);
    svg_attr(slot, "stroke", WAITING); svg_attr(slot, "stroke-width", "1.4");
    let stream_ink = path(stream, str("M0 0h", b.w), PATCH, 12.0);
    let initial = flight(i, a.w, false);
    let patch = flight(i, a.w, true);
    var requests: RequestMark[2] = [RequestMark { group: 0, dot: 0, data: 0 }; 2];
    for index in count {
        let request = group(world); svg_attr(request, "data-request", str(i, "-", index)); show(request, false);
        let dot = svg_node(request, "circle", "");
        svg_attr(dot, "r", "3.5"); svg_attr(dot, "fill", WAITING);
        let data = rect(request, -9.0, -6.0, 18.0, 12.0, READY, 1.0);
        requests[index] = RequestMark { group: request, dot: dot, data: data };
    }
    rows[i] = Row { tree: a, network: b, tree_ink: ink, tree_holes: holes, network_group: stream,
                    network_ink: stream_ink, network_slot: slot, initial_flight: initial,
                    patch_flight: patch, requests: requests };
}
fn chart_rect(parent: i32, x: f64, y: f64, w: f64, h: f64, fill: const u8[:]) -> i32 {
    return rect(parent, x, y, w, h, fill, min(2.0, h / 3.0));
}
fn placeholder(parent: i32, x: f64, y: f64, w: f64, h: f64) {
    let outline = chart_rect(parent, x, y, w, h, "none");
    svg_attr(outline, "stroke", "#51685e"); svg_attr(outline, "stroke-dasharray", "3 4");
}
fn build_browser(i: i64, component: Component) {
    let parent = if component.parent >= 0 { rows[component.parent].browser_group } else { world };
    let empty = group(parent);
    let content = group(parent);
    svg_attr(content, "data-browser-row", str(i)); svg_attr(content, "data-component-role", component_kind(i));
    rows[i].browser_group = content; rows[i].browser_slot = empty;
    let x = browser.x + 20.0; let y = browser.y + 48.0;
    let w = browser.w - 40.0; let h = browser.h - 68.0;
    if i == 0 {
        chart_rect(content, x, y + h * 0.03, w * 0.24, 9.0, WAITING);
        chart_rect(content, x + w * 0.66, y + h * 0.03, w * 0.34, 5.0, "#668177");
    } else if i == 1 {
        chart_rect(content, x, y + h * 0.12, w * 0.64, 9.0, "#d0ded3");
        chart_rect(content, x, y + h * 0.12 + 16.0, w * 0.40, 4.0, "#536e63");
    } else if i == 2 {
        chart_rect(content, x, y + h * 0.21, w, 1.0, "#314a41");
    } else if i < 6 {
        let card_w = (w - 16.0) / 3.0;
        let left = x + (i - 3) * (card_w + 8.0);
        let top = y + h * 0.27; let card_h = h * 0.18;
        placeholder(empty, left, top, card_w, card_h);
        let card = chart_rect(content, left, top, card_w, card_h, "#192b27");
        svg_attr(card, "stroke", "#395749");
        chart_rect(content, left + 9.0, top + card_h * 0.18, card_w - 18.0, 4.0, "#647d70");
        chart_rect(content, left + 9.0, top + card_h * 0.4, (card_w - 18.0) * 0.7, card_h * 0.24, READY);
        chart_rect(content, left + 9.0, top + card_h * 0.8, card_w - 18.0, 3.0, "#537d68");
    } else if i == 6 {
        chart_rect(content, x, y + h * 0.50, w * 0.43, 7.0, "#becfc2");
    } else if i == 7 {
        for item in 3 { chart_rect(content, x + item * w * 0.22, y + h * 0.55, w * 0.17, 5.0, "#6f8a7c"); }
    } else if i == 8 {
        let top = y + h * 0.60;
        placeholder(empty, x, top, w, h * 0.13);
        let chart = chart_rect(content, x, top, w, h * 0.13, "#142620"); svg_attr(chart, "stroke", "#314a41");
        for bar in 12 {
            let height = h * (0.018 + ((bar * 7) % 11) / 150.0);
            chart_rect(content, x + 8.0 + bar * (w - 16.0) / 12.0,
                  top + h * 0.112 - height, (w - 24.0) / 12.0 - 3.0, height, if bar % 3 == 0 { PATCH } else { READY });
        }
    } else if i == 9 {
        let list = chart_rect(content, x, y + h * 0.77, w, h * 0.185, "none"); svg_attr(list, "stroke", "#314a41");
    } else if i < 19 {
        let top = y + h * (0.79 + (i - 10) * 0.018);
        placeholder(empty, x + 6.0, top, w - 12.0, 3.0);
        chart_rect(content, x + 6.0, top, w * 0.30, 3.0, if component.first > 0.0 { PATCH } else { "#789b88" });
        chart_rect(content, x + w * 0.40, top, w * 0.22, 3.0, "#4e6e5e");
        chart_rect(content, x + w * 0.75, top, w * 0.18, 3.0, "#668573");
    } else {
        chart_rect(content, x, y + h * 0.98, w, 1.0, "#3c574a");
    }
}
fn build() {
    svg_clear();
    if mobile {
        svg_attr(0, "viewBox", "0 0 600 1060");
        browser = Box { x: 24.0, y: 26.0, w: 552.0, h: 330.0 };
        network = Box { x: 24.0, y: 386.0, w: 248.0, h: 620.0 };
        tree = Box { x: 300.0, y: 386.0, w: 230.0, h: 620.0 }; port = 568.0;
    } else {
        svg_attr(0, "viewBox", "0 0 1160 590");
        browser = Box { x: 24.0, y: 48.0, w: 300.0, h: 486.0 };
        network = Box { x: 368.0, y: 48.0, w: 280.0, h: 486.0 };
        tree = Box { x: 692.0, y: 48.0, w: 342.0, h: 486.0 }; port = 1110.0;
    }
    world = group(0);
    let scale = if mobile { 1.2 } else { 1.0 };
    scene_panels::browser(world, browser.x, browser.y, browser.w, browser.h, "Browser  /dashboard", scale);
    scene_panels::network(world, network.x, network.y, network.w, network.h, "Network", scale);
    panel(tree, "Components");
    let io = label(world, port, tree.y + 24.0, "I/O", if mobile { 16.0 } else { 11.0 }, "#8a9e96");
    svg_attr(io, "text-anchor", "middle");
    for component, i in components { build_row(i, component); }
    cursor = path(world, "", "#d6e9da", 1.2); svg_attr(cursor, "data-serializer", "");
    for component, i in components { build_browser(i, component); }
}
fn draw_flight(flying: Flight, row: const Row&, start: f64, hollow: bool) {
    let active = phase >= start && phase < start + 0.6;
    show(flying.node, active);
    if !active { return; }
    let p = ease_out((phase - start) / 0.6);
    let x = mix(row.tree.x, row.network.x, p);
    let scale = mix(1.0, row.network.w / row.tree.w, p);
    svg_attr(flying.node, "transform", str("translate(", x, " ", row.tree.y, ") scale(", scale, " 1)"));
    show(flying.full, !hollow); show(flying.hollow, hollow);
}
fn draw_request(row: const Row&, index: i64, count: i64, ends: f64) {
    let packet = row.requests[index];
    let starts = 0.05 + index * 0.06;
    let active = phase >= starts && phase < ends;
    show(packet.group, active);
    if !active { return; }
    let y_port = row.tree.y + (if index == 0 { -8.0 } else { 13.0 });
    var x = port; var y = y_port;
    let leaves = phase < starts + 0.55;
    let returns = phase >= ends - 0.55;
    if leaves {
        let p = smooth((phase - starts) / 0.55);
        x = mix(row.tree.x + row.tree.w, port, p);
        y = mix(row.tree.y, y_port, p) - sin(p * 3.141592653589793) * 12.0;
    } else if returns {
        let p = smooth((phase - (ends - 0.55)) / 0.55);
        x = mix(port, row.tree.x + gap_x(row.tree, count, index) + gap_width(row.tree) * 0.5, p);
        y = mix(y_port, row.tree.y, p) + sin(p * 3.141592653589793) * 10.0;
    }
    translate(packet.group, x, y);
    show(packet.dot, !returns); show(packet.data, returns);
    opacity(packet.dot, if leaves || returns { 1.0 } else { 0.45 });
}
fn draw() {
    opacity(world, 1.0 - smooth((phase - 12.8) / 0.9));
    for timing, i in timeline {
        let row = &rows[i]; let component = components[i];
        let ready = phase >= timing.ready;
        svg_attr(row.tree_ink, "stroke", if ready { READY } else { WAITING });
        opacity(row.tree_ink, if ready { 0.9 } else { 0.38 });
        let count = count_requests(component);
        for index in count {
            let returns = if index == 0 { component.first } else { component.second };
            let received = phase >= returns;
            svg_attr(row.tree_holes[index], "fill", if received { READY } else { PANEL });
            svg_attr(row.tree_holes[index], "stroke-dasharray", if received { "none" } else { "2 3" });
            draw_request(row, index, count, returns);
        }
        let initial = phase >= timing.initial; let received = phase >= timing.received;
        opacity(row.network_group, if initial { 1.0 } else { 0.0 });
        opacity(row.network_slot, if received { 0.0 } else { 1.0 });
        opacity(row.network_ink, if received { 1.0 } else { 0.0 });
        svg_attr(row.network_ink, "stroke", if timing.deferred { PATCH } else { READY });
        opacity(row.browser_slot, if initial && phase < timing.reveal { 0.6 } else { 0.0 });
        opacity(row.browser_group, smooth((phase - timing.reveal) / 0.28));
        draw_flight(row.initial_flight, row, timing.emit, timing.deferred);
        if timing.deferred { draw_flight(row.patch_flight, row, timing.patch, false); }
    }
    var scan = -0.55; var waiting = false;
    for timing, i in timeline {
        if phase < timing.visit { break; }
        scan = i - 0.55;
        if phase < timing.emit { waiting = true; break; }
        scan += smooth((phase - timing.emit) / 0.38);
    }
    let y = tree.y + 66.0 + scan * y_gap(tree);
    svg_attr(cursor, "d", str("M", tree.x + 12.0, " ", y, "H", tree.x + tree.w - 12.0));
    svg_attr(cursor, "stroke", if waiting { WAITING } else { "#d6e9da" });
}

export fn initialize(width: f64, reduced: bool) {
    mobile = width < 720.0;
    paused = reduced; phase = if reduced { 7.5 } else { 0.0 }; initialized = true;
    svg_attr(0, "role", "img");
    svg_attr(0, "aria-label", "Concurrent component requests, stable late output slots and browser reveal policies");
    rebuild_timeline(); build(); draw();
}
export fn resize(width: f64) {
    if !initialized || mobile == (width < 720.0) { return; }
    mobile = width < 720.0; build(); draw();
}
export fn set_order(next: i32) {
    if next < NATURAL || next > TOGETHER || next == order { return; }
    order = next; phase = 0.0; rebuild_timeline(); draw();
}
export fn is_paused() -> bool { return paused; }
export fn toggle() { paused = !paused; }
export fn reduce_motion() { paused = true; }
export fn reset_clock() { last_time = -1.0; last_frame = -1.0; }
export fn tick(milliseconds: f64) {
    if paused { return; }
    if last_time >= 0.0 { phase += min(0.1, max(0.0, (milliseconds - last_time) / 1000.0)); }
    last_time = milliseconds;
    if phase >= 14.0 { phase -= 14.0; }
    if last_frame < 0.0 || milliseconds - last_frame >= 1000.0 / 30.0 {
        draw(); last_frame = milliseconds;
    }
}
fn main() {}
