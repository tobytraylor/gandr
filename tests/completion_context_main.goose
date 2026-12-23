import std;
import completion_context from "../build/dec20-context/completion_context";

fn emit(source: const u8[:], cursor: i64) {
    let ctx = completion_context::inspect(source, cursor);
    var close: u8[>..] = [];
    let has_close = completion_context::closing_text(ctx, source, cursor, close);
    var out: u8[>..] = [];
    format(out, ctx.mode, "|", ctx.tag, "|", ctx.prefix, "|", ctx.top, "|", ctx.used, "|", has_close, "|", close, "|", ctx.fragment);
    print(out);
}
fn emit_end(source: const u8[:]) { emit(source, source.len); }
fn emit_marked(source: const u8[:]) {
    let at = find(source, "|"); assert(at >= 0);
    var body: u8[>..] = []; body.append(source[..at]); body.append(source[at + 1..]); emit(body, at);
}
fn main() {
    emit_end("fn App() { return <main cl");
    emit_end("fn App() { return <main class=\"a b\" id=\"x\" ti");
    emit_end("fn App() { return <main><p></");
    emit_end("fn App() { return <main><input>");
    emit_end("fn App() { return <main><Card />");
    emit_end("fn App() { return <>");
    emit_end("fn App() { return <p>{item <");
    emit_end("fn App() { return <div title=\"<ma");
    emit_marked("fn App() { return <main>|  </main>");
    emit_end("fn App() { return <main><p></p");
    emit_end("fn App() { return <><span>");
    emit_end("fn App() { return <><input>");
    emit_end("fn App() { return <>Hello<span>");
    emit_end("fn App() { return <main><input><p>");
    emit_end("fn App() { return <main\n class=\"x\"\n ti");
    emit_end("// <main");
    emit_end("fn App() { let smaller = a < b;");
    emit_marked("fn App() { return <>| \n </> followed");
}
