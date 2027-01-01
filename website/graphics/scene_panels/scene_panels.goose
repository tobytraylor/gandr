// Shared frame geometry for the website's SVG walkthroughs.
namespace scene_panels;
import std;

extern fn svg_node(parent: i32, kind: const u8[:], text: const u8[:]) -> i32;
extern fn svg_attr(id: i32, name: const u8[:], value: const u8[:]);

fn number(node: i32, name: const u8[:], value: f64) {
    svg_attr(node, name, str(value));
}

fn rect(parent: i32, x: f64, y: f64, w: f64, h: f64, radius: f64, style: const u8[:]) {
    let node = svg_node(parent, "rect", "");
    number(node, "x", x); number(node, "y", y);
    number(node, "width", w); number(node, "height", h);
    number(node, "rx", radius); svg_attr(node, "class", style);
}

fn label(parent: i32, x: f64, y: f64, text: const u8[:], size: f64, style: const u8[:]) {
    let node = svg_node(parent, "text", text);
    number(node, "x", x); number(node, "y", y); number(node, "font-size", size);
    svg_attr(node, "font-family", "ui-monospace,monospace");
    svg_attr(node, "class", style);
}

fn browser(parent: i32, x: f64, y: f64, w: f64, h: f64, address: const u8[:], scale: f64 = 1.0) {
    let frame = svg_node(parent, "g", "");
    svg_attr(frame, "data-scene-panel", "browser");
    rect(frame, x, y, w, h, 7.0, "demo-browser-surface");
    rect(frame, x + 1.0, y + 1.0, w - 2.0, 33.0, 6.0, "demo-browser-toolbar");
    for i in 3 {
        let dot = svg_node(frame, "circle", "");
        number(dot, "cx", x + 13.0 + i * 9.0);
        number(dot, "cy", y + 17.0);
        number(dot, "r", 2.5); svg_attr(dot, "class", "demo-browser-dot");
    }
    rect(frame, x + 47.0, y + 8.0, w - 59.0, 19.0, 5.0, "demo-browser-address");
    label(frame, x + 55.0, y + 21.5, address, 11.0 * scale, "demo-browser-title");
}

fn network(parent: i32, x: f64, y: f64, w: f64, h: f64, title: const u8[:], scale: f64 = 1.0) {
    let frame = svg_node(parent, "g", "");
    svg_attr(frame, "data-scene-panel", "network");
    rect(frame, x, y, w, h, 6.0, "demo-network-surface");
    rect(frame, x + 15.0, y + 14.0, 11.0, 7.0, 2.0, "demo-network-packet");
    label(frame, x + 34.0, y + 23.0, title, 12.0 * scale, "demo-network-title");
}
