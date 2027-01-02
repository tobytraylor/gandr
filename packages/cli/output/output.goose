namespace build_output;
import std;
import os;
import terminal from "../third_party/goose_terminal";

extern fn gandr_output_is_tty() -> i32;
extern fn gandr_output_columns() -> i64;

var capabilities = terminal::Capabilities {};
var live = false;
var steps:        i64    = 0;
var completed:    i64    = 0;
var ticks:        i64    = 0;
var label:        u8[64] = [0; 64];
var label_length: i64    = 0;

fn active() -> bool { return live; }

fn draw(final: bool) {
    if !live { return; }
    var frame: u8[>..] = []; var tick_label: u8[>..] = []; tick_label.append(label[..label_length]);
    if !final { tick_label.push(' '); tick_label.push("|/-\\"[ticks % 4]); }
    let width = min(24, max(1, capabilities.columns - 32));
    var result = terminal::progress(capabilities, completed, steps, width, tick_label, final, frame);
    if result != terminal::Error.None { result = terminal::spinner(capabilities, ticks, label[..label_length], final, frame); }
    if result == terminal::Error.None {
        if capabilities.color {
            var styled: u8[>..] = [];
            styled.append("\x1b[36m"); styled.append(frame); styled.append("\x1b[0m");
            write_stderr(styled);
        } else { write_stderr(frame); }
    }
    else { write_stderr("\n"); live = false; }
}

fn begin(total: i64) {
    live = false; steps = total; completed = 0; ticks = 0; label_length = 0;
    var term:    u8[>..] = []; env("TERM", term);
    var ignored: u8[>..] = []; let no_color = env("NO_COLOR", ignored);
    ignored.clear(); if env("GANDR_TRACE_BUILD", ignored) && ignored == "1" { return; }
    capabilities = terminal::resolve(terminal::Facts {
        tty:      gandr_output_is_tty() != 0, dumb: term == "dumb",
        no_color: no_color, columns: gandr_output_columns(),
    });
    if total <= 0 || !capabilities.redraw { return; }
    live = true; var frame: u8[>..] = [];
    if terminal::line(capabilities, terminal::Style.Emphasis, "Gandr build", frame) == terminal::Error.None { write_stderr(frame); }
}

fn set_label(name: const u8[:]) {
    label_length = min(name.len, label.len);
    for i in label_length { label[i] = name[i]; }
}
fn stage(name: const u8[:]) {
    if !live { return; }
    set_label(name); ticks = 0; draw(false);
}
fn tick() { if live { ticks++; draw(false); } }
fn advance(name: const u8[:]) {
    if !live { return; }
    completed = min(steps, completed + 1); set_label(name); draw(false);
}
fn finish(success: bool) {
    if !live { return; }
    if success { completed = steps; }
    set_label(if success { "Complete" } else { "Failed" }); draw(true);
    var frame: u8[>..] = [];
    if terminal::line(capabilities, if success { terminal::Style.Success } else { terminal::Style.Failure }, if success { "Build complete" } else { "Build failed" }, frame) == terminal::Error.None { write_stderr(frame); }
    live = false;
}
