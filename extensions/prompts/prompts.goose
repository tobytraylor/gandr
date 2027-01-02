// Small inline, deterministic prompt primitives for native Goose tools.
// Terminal ownership stays with the caller: feed a Session bytes from a TTY,
// pipe or fixture and print the returned transcript as desired.
import std;
import os;
namespace prompts;

enum Status { Accepted, Cancelled, EndOfInput, IoError, Invalid }
enum Style { Emphasis, Accent }

struct Result {
    status:     Status  = Status.Invalid,
    index:      i64     = -1,
    bool_value: bool    = false,
    value:      u8[>..] = [],
}

root struct Session {
    input:      u8[>..] = [],
    position:   i64     = 0,
    transcript: u8[>..] = [],
    native:     bool    = false,
    color:      bool    = false,
}

fn init(s: Session&, input: const u8[:]) {
    s.input.clear(); s.input.append(input); s.position = 0; s.transcript.clear(); s.native = false; s.color = false;
}

extern fn prompt_native_terminal() -> i32;

fn init_native(s: Session&, style: bool = false) {
    s.input.clear(); s.position = 0; s.transcript.clear(); s.native = true;
    s.color = false;
    if style && prompt_native_terminal() != 0 {
        var term: u8[>..] = []; var no_color: u8[>..] = [];
        s.color = env("TERM", term) && term.len > 0 && term != "dumb" && !env("NO_COLOR", no_color);
    }
}

fn write_label(s: const Session&, label: const u8[:], style: Style = Style.Emphasis) {
    if s.color { write_stdout(if style == Style.Accent { "\x1b[1;36m" } else { "\x1b[1m" }); }
    write_stdout(label);
    if s.color { write_stdout("\x1b[0m"); }
}

fn finish(s: Session&, status: Status, value: const u8[:] = "", index: i64 = -1, bool_value: bool = false) -> Result {
    var result = Result { status: status, index: index, bool_value: bool_value };
    result.value.append(value);
    return result;
}

fn next_line(s: Session&, out: u8[>..]&) -> Status {
    if s.position >= s.input.len { return Status.EndOfInput; }
    let start = s.position;
    while s.position < s.input.len && s.input[s.position] != '\n' { s.position++; }
    let end = if s.position > start && s.input[s.position - 1] == '\r' { s.position - 1 } else { s.position };
    out.append(s.input[start..end]);
    if s.position < s.input.len { s.position++; }
    if out.len == 1 && out[0] == 3 { return Status.Cancelled; }
    return Status.Accepted;
}

fn header(s: Session&, prompt: const u8[:]) {
    s.transcript.append(prompt); s.transcript.append(" ");
}

fn text(s: Session&, prompt: const u8[:], fallback: const u8[:] = "", required: bool = false) -> Result {
    if s.native { return native_text_impl(s, prompt, fallback, required); }
    header(s, prompt);
    var answer: u8[>..] = [];
    let status = next_line(s, answer);
    if status == Status.EndOfInput { return finish(s, status); }
    if status == Status.Cancelled { return finish(s, status); }
    if answer.len == 0 {
        if required && fallback.len == 0 { return finish(s, Status.Invalid); }
        answer.append(fallback);
    }
    s.transcript.append(answer); s.transcript.push('\n');
    return finish(s, Status.Accepted, answer);
}

fn confirm(s: Session&, prompt: const u8[:], fallback: bool = false) -> Result {
    if s.native { return native_confirm_impl(s, prompt, fallback); }
    header(s, prompt); s.transcript.append(if fallback { " [Y/n] " } else { " [y/N] " });
    var answer: u8[>..] = [];
    let status = next_line(s, answer);
    if status == Status.EndOfInput || status == Status.Cancelled { return finish(s, status); }
    var value = fallback;
    if answer == "y" || answer == "Y" || answer == "yes" || answer == "YES" { value = true; }
    else if answer == "n" || answer == "N" || answer == "no" || answer == "NO" { value = false; }
    else if answer.len > 0 { return finish(s, Status.Invalid); }
    s.transcript.append(if value { "yes\n" } else { "no\n" });
    return finish(s, Status.Accepted, "", -1, value);
}

fn select(s: Session&, prompt: const u8[:], options: const u8[:][>..], fallback: i64 = -1) -> Result {
    if s.native { return native_select_impl(s, prompt, copy(options), fallback); }
    header(s, prompt);
    for option, i in options { format(s.transcript, "  ", i + 1, ") ", option, "\n"); }
    var answer: u8[>..] = [];
    let status = next_line(s, answer);
    if status == Status.EndOfInput || status == Status.Cancelled { return finish(s, status); }
    var chosen: i64 = fallback;
    if answer.len > 0 {
        var parsed: i64 = 0;
        var numeric = true;
        for c in answer { if c < '0' || c > '9' { numeric = false; } else { parsed = parsed * 10 + (c - '0'); } }
        if numeric { chosen = parsed - 1; }
        else { chosen = -1; for option, i in options { if option == answer { chosen = i; } } }
    }
    if chosen < 0 || chosen >= options.len { return finish(s, Status.Invalid); }
    s.transcript.append(options[chosen]); s.transcript.push('\n');
    return finish(s, Status.Accepted, options[chosen], chosen);
}

// Native line input is deliberately a blocking, line-oriented backend. It
// does not alter terminal modes or enter an alternate screen. The adapter
// returns 1 for a line, 0 for clean EOF and -1 for a read error.
extern fn native_line(out: u8[>..]&) -> i32;

fn native_text_impl(s: Session&, prompt: const u8[:], fallback: const u8[:] = "", required: bool = false) -> Result {
    header(s, prompt); write_label(s, prompt); write_stdout(" "); flush_stdout();
    var answer: u8[>..] = []; let code = native_line(answer);
    if code < 0 { return finish(s, Status.IoError); }
    if code == 0 { return finish(s, Status.EndOfInput); }
    if answer.len == 1 && answer[0] == 3 { return finish(s, Status.Cancelled); }
    if answer.len == 0 { if required && fallback.len == 0 { return finish(s, Status.Invalid); } answer.append(fallback); }
    write_stdout(answer); write_stdout("\n"); s.transcript.append(answer); s.transcript.push('\n');
    return finish(s, Status.Accepted, answer);
}

fn native_confirm_impl(s: Session&, prompt: const u8[:], fallback: bool = false) -> Result {
    header(s, prompt); write_label(s, prompt); write_stdout(if fallback { " [Y/n] " } else { " [y/N] " }); flush_stdout();
    var answer: u8[>..] = []; let code = native_line(answer);
    if code < 0 { return finish(s, Status.IoError); }
    if code == 0 { return finish(s, Status.EndOfInput); }
    if answer.len == 1 && answer[0] == 3 { return finish(s, Status.Cancelled); }
    var value = fallback;
    if answer == "y" || answer == "Y" || answer == "yes" || answer == "YES" { value = true; }
    else if answer == "n" || answer == "N" || answer == "no" || answer == "NO" { value = false; }
    else if answer.len > 0 { return finish(s, Status.Invalid); }
    write_stdout(if value { "yes\n" } else { "no\n" }); s.transcript.append(if value { "yes\n" } else { "no\n" });
    return finish(s, Status.Accepted, "", -1, value);
}

fn native_select_impl(s: Session&, prompt: const u8[:], options: const u8[:][>..], fallback: i64 = -1) -> Result {
    header(s, prompt); write_label(s, prompt); write_stdout("\n");
    for option, i in options {
        var line: u8[>..] = []; format(line, "  ", i + 1, ") ", option);
        if i == fallback { write_label(s, line, Style.Accent); } else { write_stdout(line); }
        write_stdout("\n"); s.transcript.append(line); s.transcript.push('\n');
    }
    flush_stdout();
    var answer: u8[>..] = []; let code = native_line(answer);
    if code < 0 { return finish(s, Status.IoError); }
    if code == 0 { return finish(s, Status.EndOfInput); }
    if answer.len == 1 && answer[0] == 3 { return finish(s, Status.Cancelled); }
    var chosen: i64 = fallback; if answer.len > 0 { var parsed: i64 = 0; var numeric = true; for c in answer { if c < '0' || c > '9' { numeric = false; } else { parsed = parsed * 10 + (c - '0'); } } if numeric { chosen = parsed - 1; } else { chosen = -1; for option, i in options { if option == answer { chosen = i; } } } }
    if chosen < 0 || chosen >= options.len { return finish(s, Status.Invalid); }
    write_stdout(options[chosen]); write_stdout("\n"); s.transcript.append(options[chosen]); s.transcript.push('\n');
    return finish(s, Status.Accepted, options[chosen], chosen);
}
