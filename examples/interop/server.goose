// A native Goose server for the prototype and two delayed data sources.
import std;
import os;
import json;
import net from "../../.tools/research/goose-net";
import net.http;
import resume_server;
import ports from "../../build/config";

fn endpoint(req: const http::Request&, res: http::Response&) {
    let a = req.path == "/api/a";
    let entered = clock_ns();
    sleep_ms(if a { 300 } else { 500 });
    if !a && find(req.query, "mode=1") >= 0 {
        http::json_error(res, http::Status.InternalServerError, "deliberate prototype failure");
        return;
    }
    res.content_type.clear();
    res.content_type.append("application/json");
    if !a && find(req.query, "mode=3") >= 0 { res.body.append("{bad json"); return; }
    if !a && find(req.query, "mode=4") >= 0 { res.body.append("{\"value\":\"wrong\"}"); return; }
    format(res.body, "{\"label\":\"Source ", if a { "A" } else { "B" }, "\",\"value\":", if a { 17 } else { 25 },
           ",\"entered_ns\":", entered, ",\"payload\":\"");
    let large = find(req.query, "mode=2") >= 0;
    let oversized = find(req.query, "mode=5") >= 0;
    for i in (if oversized { 140000 } else if large { 32000 } else { 16 }) {
        res.body.push(('a' + i % 26) as u8);
    }
    res.body.append("\"}");
}

fn handle(req: const http::Request&, res: http::Response&) {
    if req.method != http::Method.Get { http::json_error(res, http::Status.MethodNotAllowed, "GET only"); return; }
    res.headers.append("Cache-Control: no-store\r\n");
    if req.path == "/resume" || req.path == "/resume/" {
        res.content_type.clear();
        res.content_type.append("text/html; charset=utf-8");
        resume_server::page(res.body);
        return;
    }
    if req.path == "/resume/state.bin" {
        res.content_type.clear();
        res.content_type.append("application/octet-stream");
        resume_server::image(res.body);
        return;
    }
    if req.path == "/api/a" || req.path == "/api/b" { endpoint(req, res); return; }
    if req.path == "/health" { http::text(res, http::Status.Ok, "ok"); return; }
    let path = if req.path == "/" { "/index.html" } else { req.path };
    let allowed = path == "/index.html" || path == "/bridge.js" || path == "/app.wasm" || path == "/style.css" ||
        path == "/resume-bridge.js" || path == "/resume.wasm" ||
        path == "/vendor/runtime.js" || path == "/vendor/memory.js" || path == "/vendor/float.js" ||
        path == "/vendor/std.js" || path == "/vendor/math.js";
    if !allowed { http::json_error(res, http::Status.NotFound, "not found"); return; }
    var disk: u8[>..] = [];
    format(disk, "build/public", path);
    if !read_file(disk, res.body) { http::json_error(res, http::Status.NotFound, "file missing"); return; }
    res.content_type.clear();
    res.content_type.append(if ends_with(path, ".wasm") { "application/wasm" }
        else if ends_with(path, ".js") { "text/javascript; charset=utf-8" }
        else if ends_with(path, ".css") { "text/css; charset=utf-8" }
        else { "text/html; charset=utf-8" });
}

thread_fn serve(server: net::Socket) {
    // One blocking connection per worker. Separate poll loops on one listener
    // can still capture multiple idle connections before a handler runs.
    // This small test server needs deterministic overlap, not multiplexing.
    loop {
        let conn = net::accept(server);
        if !conn.ok() { continue; }
        conn.set_timeout(5000);
        var raw: u8[>..] = [];
        let req, outcome = http::read_request(conn, raw);
        var res = http::new_response();
        match outcome {
            Ready => handle(req, res),
            Reject r => http::json_error(res, r.status, http::reason(r.status)),
            Closed => {},
        }
        http::send_response(conn, res);
        conn.close();
    }
}

fn main() {
    let argv = args();
    var port: i64 = local_ports::PROTOTYPE;
    if argv.len > 1 {
        let value, valid = parse_int(argv[1]);
        if !valid { abort("port must be in Gandr range 5575..5599"); }
        port = value;
    }
    if !local_ports::valid(port) { abort("port must be in Gandr range 5575..5599"); }
    let server = net::listen(port, "127.0.0.1");
    if !server.ok() { abort(net::last_error()); }
    print("Goose Wasm prototype: http://127.0.0.1:", port);
    var workers: i64[>..] = [];
    for i in 6 { workers.push(thread_spawn(serve, server)); }
    for id in workers { thread_wait(id); }
}
