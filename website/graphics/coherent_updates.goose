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
    y: f64, start: f64, end: f64,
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
    let d = Box { x: 12.0, y: 46.0, w: 576.0, h: 149.0 };
    let a = Box { x: 12.0, y: 205.0, w: 576.0, h: 44.0 };
    svg_attr(0, "viewBox", "0 0 600 450");
    svg_attr(0, "role", "img");
    svg_attr(0, "aria-label", "Request results wait in a staged dashboard update while activity can publish independently");
    scene_panels::browser(0, 1.0, 1.0, 598.0, 260.0, "Browser  /dashboard", 1.35);
    scene_panels::network(0, 1.0, 271.0, 598.0, 178.0, "Network · staged results", 1.35);
    dashboard = panel(d, "Dashboard", "#1b2a3e");
    activity = rect(a, "#1b2a3e", 6.0);
    label(a.x + 20.0, a.y + 27.0, "Activity", 17.0, MUTED);
    month = label(d.x + d.w - 20.0, d.y + 31.0, "", 25.0, INK, "end");
    svg_attr(month, "data-published", "month");
    let names = ["Revenue", "Expenses", "Profit"];
    for name, index in names {
        let x = d.x + 20.0 + index * (d.w - 40.0) / 3.0;
        label(x, d.y + 68.0, name, 17.0, MUTED);
        metrics[index] = label(x, d.y + 103.0, "", 28.0, INK);
        svg_attr(metrics[index], "data-published", name);
    }
    dashboard_status = label(d.x + 20.0, d.y + 132.0, "", 17.0, MUTED);
    activity_value = label(a.x + 120.0, a.y + 29.0, "", 23.0, ACTIVITY);
    svg_attr(activity_value, "data-published", "activity");
    activity_status = label(a.x + a.w - 20.0, a.y + 27.0, "", 17.0, MUTED, "end");
    let requests = ["GET 102 · Revenue", "GET 202 · Expenses", "GET 301"];
    for request, index in requests {
        let x = 18.0;
        let y = 322.0 + index * 37.0;
        let start = 307.0; let end = 467.0;
        let field = rect(Box { x: x, y: y - 15.0, w: 67.0, h: 30.0 }, "#0b1414", 4.0);
        let rail = path(str("M", start, " ", y, "H", end), LINE);
        svg_attr(rail, "stroke-dasharray", "3 4");
        let packet = rect(Box { x: -7.0, y: -4.0, w: 14.0, h: 8.0 }, ACTIVITY, 2.0);
        let value = label(x + 33.5, y + 6.0, "", 19.0, INK, "middle");
        let status = label(580.0, y + 6.0, "", 17.0, MUTED, "end");
        svg_attr(value, "data-staged", request);
        label(101.0, y + 6.0, if index == 2 { "GET 301 · Activity" } else { request }, 16.0, MUTED);
        lanes[index] = Lane { y: y, start: start, end: end, field: field, rail: rail, packet: packet, value: value, status: status };
    }
    work_status = label(18.0, 431.0, "", 16.0, MUTED);
    draft_profit = label(580.0, 431.0, "", 16.0, MUTED, "end");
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
            let position = if returning { lane.end + (lane.start - lane.end) * fraction }
                           else { lane.start + (lane.end - lane.start) * fraction };
            svg_attr(lane.packet, "transform", str("translate(", position, " ", lane.y, ")"));
            svg_attr(lane.packet, "fill", if returning { color } else { PENDING });
        }
    }
}
export fn resize(_width: f64) {
    if initialized { return; }
    initialized = true; build(); draw();
}
export fn render(next: i32, frame: i32) {
    stage = min(5, max(0, next)); progress = min(10, max(0, frame));
    if initialized { draw(); }
}
fn main() {}
