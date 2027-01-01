// Goose adaptation of the Graphics Experiments coherent-update illustration.
// Stage and tick come from the landing page's GSX signals.
import std;
import scene_panels from "./scene_panels";

extern fn svg_node(parent: i32, kind: const u8[:], text: const u8[:]) -> i32;
extern fn svg_attr(id: i32, name: const u8[:], value: const u8[:]);
extern fn svg_text(id: i32, text: const u8[:]);
extern fn svg_clear();

const LINE = "#34423e";
const INK = "#e4e9df";
const MUTED = "#8da499";
const READY = "#9bd7bc";
const PENDING = "#e6aa76";
const ACTIVITY = "#8fc5df";

struct Box { x: f64, y: f64, w: f64, h: f64 }
struct Lane {
    x:     f64, y: f64, start: f64, end: f64,
    field: i32, rail: i32, packet: i32, value: i32, status: i32,
}
var lanes:            Lane[3];
var dashboard:        i32;
var activity:         i32;
var month:            i32;
var metrics:          i32[3];
var dashboard_status: i32;
var activity_status:  i32;
var work_status:      i32;
var draft_profit:     i32;
var activity_value:   i32;
var stage = 0;
var progress = 0;
var initialized = false;
var mobile = false;

fn number_attr(node: i32, name: const u8[:], value: f64) { svg_attr(node, name, str(value)); }
fn label(x: f64, y: f64, text: const u8[:], size: f64, color: const u8[:], anchor: const u8[:] = "start") -> i32 {
    let node = svg_node(0, "text", text);
    number_attr(node, "x", x); number_attr(node, "y", y);
    number_attr(node, "font-size", size);
    svg_attr(node, "font-family", "ui-monospace,monospace");
    svg_attr(node, "fill", color); svg_attr(node, "text-anchor", anchor);
    return node;
}
fn rect(box: Box, fill: const u8[:], radius: f64) -> i32 {
    let node = svg_node(0, "rect", "");
    number_attr(node, "x", box.x); number_attr(node, "y", box.y);
    number_attr(node, "width", box.w); number_attr(node, "height", box.h);
    number_attr(node, "rx", radius); svg_attr(node, "fill", fill);
    return node;
}
fn panel(box: Box, title: const u8[:], fill: const u8[:] = "#111c1b") -> i32 {
    let node = rect(box, fill, 6.0);
    svg_attr(node, "stroke", LINE);
    label(box.x + 20.0, box.y + 28.0, title, 14.0, MUTED);
    return node;
}
fn path(data: const u8[:], color: const u8[:]) -> i32 {
    let node = svg_node(0, "path", "");
    svg_attr(node, "d", data); svg_attr(node, "stroke", color); svg_attr(node, "fill", "none");
    return node;
}
fn build() {
    svg_clear();
    let d = if mobile { Box { x: 24.0, y: 54.0, w: 552.0, h: 230.0 } } else { Box { x: 24.0, y: 64.0, w: 432.0, h: 268.0 } };
    let a = if mobile { Box { x: 24.0, y: 308.0, w: 552.0, h: 105.0 } } else { Box { x: 24.0, y: 356.0, w: 432.0, h: 116.0 } };
    let w = if mobile { Box { x: 24.0, y: 471.0, w: 552.0, h: 268.0 } } else { Box { x: 504.0, y: 64.0, w: 552.0, h: 268.0 } };
    let aw = if mobile { Box { x: 24.0, y: 763.0, w: 552.0, h: 116.0 } } else { Box { x: 504.0, y: 356.0, w: 552.0, h: 116.0 } };
    svg_attr(0, "viewBox", if mobile { "0 0 600 903" } else { "0 0 1080 500" });
    svg_attr(0, "role", "img");
    svg_attr(0, "aria-label", "Request results wait in a staged dashboard update while activity can publish independently");
    let browser_top = d.y - 38.0;
    let network_top = w.y - 38.0;
    let scale = if mobile { 1.2 } else { 1.0 };
    scene_panels::browser(0, d.x - 10.0, browser_top, d.w + 20.0,
                          a.y + a.h + 10.0 - browser_top, "Browser  /dashboard", scale);
    scene_panels::network(0, w.x - 10.0, network_top, w.w + 20.0,
                          aw.y + aw.h + 10.0 - network_top, "Network · staged results", scale);
    dashboard = panel(d, "Dashboard", "#1b2a3e");
    activity = panel(a, "Activity · separate update", "#1b2a3e");
    month = label(d.x + 20.0, d.y + 66.0, "", 26.0, INK);
    svg_attr(month, "data-published", "month");
    let names = ["Revenue", "Expenses", "Profit"];
    for name, index in names {
        let x = d.x + 20.0 + index * (d.w - 40.0) / 3.0;
        label(x, d.y + 111.0, name, 14.0, MUTED);
        metrics[index] = label(x, d.y + 148.0, "", 28.0, INK);
        svg_attr(metrics[index], "data-published", name);
    }
    dashboard_status = label(d.x + 20.0, d.y + 196.0, "", 14.0, MUTED);
    activity_value = label(a.x + 20.0, a.y + 80.0, "", 28.0, ACTIVITY);
    svg_attr(activity_value, "data-published", "activity");
    activity_status = label(a.x + 74.0, a.y + 78.0, "", 14.0, MUTED);
    panel(w, "February requests", "#101c29");
    panel(aw, "Activity request", "#101c29");
    let requests = ["GET 102 · Revenue", "GET 202 · Expenses", "GET 301"];
    for request, index in requests {
        let box = if index == 2 { aw } else { w };
        let x = box.x + 20.0;
        let y = box.y + (if index == 2 { 75.0 } else { 89.0 + index * 83.0 });
        let start = x + 112.0; let end = box.x + box.w - 30.0;
        let field = rect(Box { x: x, y: y - 20.0, w: 92.0, h: 40.0 }, "#0b1414", 4.0);
        let rail = path(str("M", start, " ", y, "H", end), LINE);
        svg_attr(rail, "stroke-dasharray", "3 4");
        let packet = rect(Box { x: -7.0, y: -4.0, w: 14.0, h: 8.0 }, ACTIVITY, 2.0);
        let value = label(x + 46.0, y + 7.0, "", 22.0, INK, "middle");
        let status = label(start, y + 22.0, "", 13.0, MUTED);
        svg_attr(value, "data-staged", request);
        label(end, y - 14.0, request, 13.0, MUTED, "end");
        lanes[index] = Lane { x: x, y: y, start: start, end: end, field: field, rail: rail, packet: packet, value: value, status: status };
    }
    work_status = label(w.x + 20.0, w.y + w.h - 24.0, "", 14.0, MUTED);
    draft_profit = label(w.x + w.w - 20.0, w.y + w.h - 24.0, "", 14.0, MUTED, "end");
}
fn draw() {
    let committed = stage == 5;
    svg_attr(0, "data-stage", str(stage));
    svg_text(month, if committed { "February" } else { "January" });
    let published = if committed { ["160", "95", "65"] } else { ["120", "80", "40"] };
    for value, i in published { svg_text(metrics[i], value); }
    svg_text(activity_value, if stage >= 4 { "8" } else { "7" });
    svg_text(dashboard_status, if committed { "February committed together" } else if stage > 0 { "Retaining January" } else { "January committed" });
    svg_text(activity_status, if stage == 4 { "Independent commit" } else { "Current" });
    svg_text(work_status, if committed { "2/2 results committed" } else if stage >= 2 { "1/2 results ready" } else if stage > 0 { "Waiting for both results" } else { "No pending change" });
    svg_text(draft_profit, if committed { "Profit 65" } else { "Profit —" });
    svg_attr(dashboard, "stroke", if committed { READY } else if stage > 0 { PENDING } else { LINE });
    svg_attr(activity, "stroke", if stage == 4 { ACTIVITY } else { LINE });
    let start = [1, 1, 3]; let done = [2, 5, 4]; let values = ["160", "95", "8"];
    for lane, i in lanes {
        let ready = stage >= done[i]; let pending = stage >= start[i] && !ready;
        let color = if i == 2 { ACTIVITY } else { READY };
        let state_color = if ready { color } else if pending { PENDING } else { LINE };
        svg_attr(lane.field, "stroke", state_color);
        svg_attr(lane.rail, "stroke", state_color);
        svg_attr(lane.status, "fill", if pending || ready { state_color } else { MUTED });
        svg_text(lane.value, if ready { values[i] } else { "—" });
        svg_text(lane.status, if ready { if i == 0 && !committed { "Held" } else { "Ready" } } else if pending { "Pending" } else { "Idle" });
        let sending = stage == start[i] && progress < 5;
        let returning = stage == done[i] - 1 && progress >= 5 && progress < 10;
        svg_attr(lane.packet, "display", if sending || returning { "inline" } else { "none" });
        if sending || returning {
            let fraction = if returning { (progress - 5) / 5.0 } else { progress / 5.0 };
            let position = if returning { lane.end + (lane.x + 46.0 - lane.end) * fraction }
                           else { lane.start + (lane.end - lane.start) * fraction };
            svg_attr(lane.packet, "transform", str("translate(", position, " ", lane.y, ")"));
            svg_attr(lane.packet, "fill", if returning { color } else { PENDING });
        }
    }
}
export fn resize(width: f64) {
    let next = width < 720.0;
    if initialized && next == mobile { return; }
    initialized = true; mobile = next; build(); draw();
}
export fn render(next: i32, frame: i32) {
    stage = min(5, max(0, next)); progress = min(10, max(0, frame));
    if initialized { draw(); }
}
fn main() {}
