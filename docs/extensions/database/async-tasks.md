---
title: "Async database tasks / Extensions / Gandr"
description: "Typed SQLite operations through bounded native workers and owned tasks."
eyebrow: "OPTIONAL EXTENSION"
---

# Async database tasks

Keep database work off the caller while preserving typed arguments and owned results.

This guide documents an optional first-party package, not a required part of
the core platform. You can use another library or your own implementation.

## The native package slice

The optional `extensions/db` package starts from a schema and generated Goose
record, column and parameterized-query definitions. Its asynchronous adapter
uses bounded native workers and the same task ownership model as other Gandr
native operations. Query inputs are copied before work begins; successful rows
are copied into owned result values before native storage can be reused.

The [database task example](../../../extensions/db/async/AsyncSQLite.goose) shows the actual authored
program and its checked terminal output. This standalone native program uses the same task package as the server-read example below.

<!-- gandr:example {"ref":"DocDatabaseTasks"} -->
```goose
import std;
import db_async;
import db from "../../../build/packages/db";
import async_tasks from "../../../packages/runtime/tasks";
namespace q = async_tasks;

fn main() {
    var database = db_async::create();
    assert(!database.closed);

    let insertion = db_async::insert(database, "Ada", true);
    assert(db_async::read(database, insertion).status == q::PENDING);
    let inserted = db_async::finish(database, insertion);
    assert(inserted.status == q::SUCCEEDED);
    assert(inserted.value.status == db_async::Status.Inserted);

    let lookup = db_async::find(database, inserted.value.id);
    let selected = db_async::finish(database, lookup);
    assert(selected.status == q::SUCCEEDED);
    assert(selected.value.status == db_async::Status.Found);
    assert(selected.value.name_len == 3);

    db_async::close(database);
    print("Loaded: ", selected.value.name[..selected.value.name_len]);
    print("Active: ", selected.value.active);
}
```
<!-- /gandr:example -->

**Output**
<!-- gandr:example {"ref":"DocDatabaseTasksOutput"} -->
```text
Loaded: Ada
Active: true
```
<!-- /gandr:example -->

## Admission and completion

Starting work returns an owned task. The owner services completions and reads
the typed outcome; a connection cannot run conflicting SQLite operations on
multiple workers at once. Capacity failure is explicit rather than an unbounded
queue. CLI waiting helpers are conveniences for a native program, not HTTP
request handlers. The server adapter drives this work from its shared reactor; it does not use the blocking CLI helpers in a request handler.

A cancelled task loses result-delivery authority. A database write already
running may still commit: cancellation does not promise rollback or exactly-once
execution. Connection and job storage must remain alive until the worker drains.

## Shared reactor and server reads

The [SQLite server-read example](../../../examples/database_reads/DatabaseReads.gsx) renders a row on the
native server and resumes its completed state in browser Wasm without refetching.
Changing the ID or refreshing sends a generated typed server call; the browser
never receives the SQLite adapter. The component, shared record, server function,
Goose capability adapter, host and build script are the actual runnable sources.

<!-- gandr:example {"ref":"ExampleDatabaseReadsPlayer"} -->

**`DatabaseReads.gsx`**

```gsx
fn DatabaseReads() {
    signal id = 1;
    signal user = loadUser(id);
    signal name = user.found ? user.name: "No matching user";

    return (
        <section>
            <h1>Async SQLite reads</h1>
            <p>Requested user: <strong>{id}</strong></p>
            <p>Name: <strong>{name}</strong></p>
            <p>Active: <strong>{user.active}</strong></p>
            <button onClick={() => id = id == 1 ? 2: 1}>Next user</button>
            <button onClick={() => id = 99}>Missing user</button>
            <button onClick={() => refresh(user)}>Refresh</button>
        </section>
    );
}
```


**`Functions.gsx`**

```gsx
struct User {
    id: i64,
    name: string,
    active: bool,
    found: bool
}
```


**`Server.gsx`**

```gsx
extern async fn selectUser(id: i64) -> User;

server async fn loadUser(id: i64) -> User {
    return selectUser(id);
}
```


**`Backend.goose`**

```goose
namespace database_model_support;
import std;
import db_async from "../../extensions/db/async";
import db_reactor from "../../extensions/db/reactor";
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_values;
import database_model_native_values;
namespace q = async_tasks;
namespace av = async_values;
namespace values = database_model_native_values;
extern fn r_get(id: i64, tag: i32, port: i32, path: const u8[:]) -> bool;
extern fn r_cancel(id: i64, tag: i32) -> bool;
extern fn r_request_alive(id: i64) -> bool;
extern fn r_host_complete(id: i64, tag: i32, status: i32, body: const u8[:]) -> bool;
var host:         db_reactor::Host;
var seeds:        q::Task<db_async::Result>[2];
var seeded:       bool[2] = [false; 2];
var seed_started: bool[2] = [false; 2];
var initialized = false;
var failed = false;
fn initialize() {
    if initialized { return; }
    host = db_reactor::create(); initialized = true;
    if host.database.closed { failed = true; return; }
    seeds[0] = db_async::insert(host.database, "Ada", true);
    seed_started[0] = true;
}
fn ready() -> bool { return initialized && !failed && seeded[0] && seeded[1]; }
fn request(name: const u8[:], argument: i64) -> q::Request {
    assert(name == "selectUser"); return q::request(16, "", argument);
}
fn start(id: i64, tag: i32, port: i32, work: q::Request) -> bool {
    if work.operation == 1 { return r_get(id, tag, port, work.bytes[..work.size]); }
    if work.operation != 16 || !ready() || !r_request_alive(id) { return false; }
    return db_reactor::start_find(host, id, tag, work.key);
}
fn cancel(id: i64, tag: i32) -> bool {
    if initialized && db_reactor::cancel(host, id, tag) { return true; }
    return r_cancel(id, tag);
}
fn poll() {
    if !initialized { return; }
    for entry in host.pending { if entry.owner != 0 && !r_request_alive(entry.owner) { db_reactor::cancel(host, entry.owner, entry.tag); } }
    db_reactor::service(host);
    for task, i in seeds {
        if seeded[i] || !seed_started[i] { continue; }
        let result = db_async::read(host.database, task);
        if result.status == q::PENDING { continue; }
        seeded[i] = true;
        if result.status != q::SUCCEEDED || result.value.status != db_async::Status.Inserted { failed = true; }
        if task.admission.kind == 0 { db_async::release(host.database, task); }
        // Seed sequentially so public lookup IDs are deterministic across workers.
        if i == 0 && !failed { seeds[1] = db_async::insert(host.database, "Grace 🪿", false); seed_started[1] = true; }
    }
    loop {
        let completion, ok = db_reactor::take(host); if !ok { break; }
        if !r_request_alive(completion.owner) { db_reactor::cancel(host, completion.owner, completion.tag); continue; }
        var body: u8[>..] = []; var status: i32 = 500;
        let result = completion.result;
        if result.status == q::SUCCEEDED && (result.value.status == db_async::Status.Found || result.value.status == db_async::Status.Missing) {
            let row = result.value;
            let value = values::Record_User { id: row.id, name: av::text(row.name[..row.name_len]), active: row.active, found: row.status == db_async::Status.Found };
            if values::encode_Record_User(body, value) { status = 200; }
        }
        if !r_host_complete(completion.owner, completion.tag, status, body) { break; }
        assert(db_reactor::acknowledge(host, completion.owner, completion.tag));
    }
}
fn closed(id: i64) { if initialized { db_reactor::cancel(host, id, -1); } }
fn shutdown() { if initialized { assert(db_reactor::close_ready(host)); initialized = false; } }
```


**`page.goose.in`**

```text
// Native HTTP adapter; component values, continuations and publication are generated.
namespace database_model_page;
import std;
import os;
import database_model_support;
import base64;
import database_model;
import database_model_owner;
import async_tasks from "../../packages/runtime/tasks";
namespace model = database_model; namespace view = database_model_owner; namespace q = async_tasks;
extern fn r_no_store(id:i64) -> bool;
extern fn r_now() -> i64;
extern fn r_get(id: i64, tag: i32, port: i32, path: const u8[:]) -> bool;
extern fn r_timer(id: i64, tag: i32, delay: i64) -> bool;
extern fn r_cancel(id: i64, tag: i32) -> bool;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
struct Binding { tag: i32 = 0, ticket: q::Token = q::Token {} }
struct Frame { id: i64 = 0, port: i32 = 0, state: view::Owner = view::empty(), next: i32 = 1, continuation_tag: i32 = 0, next_continuation_tag: i32 = -2, failed: bool = false, bindings: Binding[128] = [Binding {}; 128] }
var frames: Frame[16]; var wasm: u8[>..] = [];
fn load_assets() { assert(read_file("build/public/database-reads.wasm", wasm)); }
fn drain(f: Frame&) {
    var admission_failed = false;
    loop {
        let work, ok = view::take_work(f.state); if !ok { break; }
        if work.kind == q::CANCEL_SCOPE {
            if f.continuation_tag != 0 && !view::has_continuations(f.state) { r_cancel(f.id, f.continuation_tag); f.continuation_tag = 0; }
            for i in 128 { if f.bindings[i].tag != 0 && f.bindings[i].ticket.owner == work.ticket.owner { database_model_support::cancel(f.id,f.bindings[i].tag); f.bindings[i] = Binding {}; } }
        } else if work.kind == q::CANCEL {
            for i in 128 { if f.bindings[i].tag != 0 && q::same(f.bindings[i].ticket, work.ticket) { database_model_support::cancel(f.id,f.bindings[i].tag); f.bindings[i] = Binding {}; } }
        } else if work.kind == q::CONTINUE {
            if f.continuation_tag != 0 { continue; }
            let tag = f.next_continuation_tag; if tag >= -1 || tag <= -2147483647 || !r_timer(f.id, tag, 0) { view::dispose(f.state); f.continuation_tag=0; f.failed=true; admission_failed=true; continue; } f.next_continuation_tag -= 1; f.continuation_tag=tag;
        } else {
            let tag = f.next; f.next++;
            if tag <= 0 || tag >= 0x7fffffff || f.bindings[tag % 128].tag != 0 {
                view::complete(f.state, work.ticket, 503, ""); continue;
            }
            f.bindings[tag % 128] = Binding { tag: tag, ticket: work.ticket };
            if !database_model_support::start(f.id,tag,f.port,work.request) {
                f.bindings[tag % 128] = Binding {}; view::complete(f.state, work.ticket, 503, "");
            }
        }
    }
    if admission_failed { r_cancel(f.id, -1); r_reply_type(f.id, 503, 0, "async continuation admission failed"); }
}
fn publish(f: Frame&) {
    drain(f); if f.failed { return; } r_cancel(f.id, -1);
    if f.state.status == q::PENDING {
        let due = view::deadline(f.state);
        if due >= 0 && !r_timer(f.id, -1, max(0, due - r_now())) { view::dispose(f.state); drain(f); r_reply_type(f.id, 503, 0, "async signal deadline admission failed"); }
        return;
    }
    if f.state.status != q::SUCCEEDED || !f.state.has_view {
        r_reply_type(f.id, if f.state.status == q::TIMED_OUT { 504 } else { 502 }, 0, "initial async signal data failed"); return;
    }
    var out: u8[>..] = [];
    out.append("""<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Async SQLite reads</title><link rel="stylesheet" href="/customer.css"></head><body><main><header><span id="solid-boot">Server rendered</span></header><div id="solid-view">""");
    model::html(out, f.state.published);
    out.append("""</div><p>Diagnostic host state (outside the held view):</p><pre id="solid-task-status"></pre><button id="solid-dispose">Dispose component</button><p>Public in-memory SQLite demo data. Native workers run queries off the event loop; the same generated read powers SSR and browser refresh. This is not durable storage or an authorization example.</p></main><script id="solid-state" type="application/octet-stream" data-wasm="/database-reads.wasm">""");
    let image: model::State[1] = [f.state.published]; base64::encode(out, image.to_bytes());
    out.append("</script><script type=\"module\" src=\"/solid-bridge.js\"></script></body></html>"); r_reply_type(f.id, 200, 1, out);
}
fn handle(id: i64, port: i32, path: const u8[:]) -> bool {
    if path=="/_gandr/db/status" { r_reply_type(id,if database_model_support::ready() {200}else{503},0,if database_model_support::ready() {"ready"}else{"initializing"});return true; }
    if path == "/database-reads.wasm" { r_reply_type(id, 200, 3, wasm); return true; }
    if path != "/database-reads" { return false; }
    r_no_store(id);
    if !database_model_support::ready() { r_reply_type(id,503,0,"database initializing"); return true; }
    let slot = id % 16; if frames[slot].id != 0 { r_reply_type(id, 503, 0, "async signal admission full"); return true; }
    frames[slot] = Frame { id: id, port: port, state: view::begin(r_now()) }; publish(frames[slot]); return true;
}
fn complete(id: i64, tag: i32, status: i32, body: const u8[:]) -> bool {
    let slot = id % 16; if frames[slot].id != id { return false; }
    if tag < -1 { if frames[slot].continuation_tag != tag { return false; } frames[slot].continuation_tag=0; view::advance(frames[slot].state,r_now()); view::continue_pending(frames[slot].state); publish(frames[slot]); return true; }
    view::advance(frames[slot].state, r_now());
    if tag > 0 {
        let binding = frames[slot].bindings[tag % 128];
        if binding.tag == tag { frames[slot].bindings[tag % 128] = Binding {}; view::complete(frames[slot].state, binding.ticket, status, body); }
    }
    publish(frames[slot]); return true;
}
fn closed(id: i64) {
    let slot = id % 16; if frames[slot].id != id { return; }
    view::dispose(frames[slot].state); drain(frames[slot]); frames[slot] = Frame {};
}
```


**`build.py`**

```python
#!/usr/bin/env python3
"""Build the source-backed native SQLite server-read/SSR example."""
from pathlib import Path
import subprocess,sys

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'scripts'))
from example_profile import capture,finish
raw,plan=capture(ROOT,'database-reads')
OUT=ROOT/'build/database_reads';OUT.mkdir(parents=True,exist_ok=True)
subprocess.run(['python3',str(ROOT/'extensions/db/build.py'),'--generate-only'],cwd=ROOT,check=True)
subprocess.run([str(ROOT/'scripts/gsxc'),'examples/database_reads/DatabaseReads.gsx','--root','DatabaseReads','--async-view','--native-host','--functions','examples/database_reads/Functions.gsx','--server-functions','examples/database_reads/Server.gsx','--support','examples/database_reads/Backend.goose','--namespace','database_model','--out',str(OUT)],cwd=ROOT,check=True)
(OUT/'database_model_page.goose').write_bytes((ROOT/'examples/database_reads/page.goose.in').read_bytes())
subprocess.run([str(ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew'),str(OUT/'client.goose'),'--stdlib',str(ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(ROOT/'build/public/database-reads.wasm')],cwd=ROOT,check=True)

finish(ROOT,'database-reads',raw,plan)
```
<!-- /gandr:example -->

One connection and two native jobs are admitted. The shared reactor alone pumps
libuv; workers copy query inputs and the owner copies successful results into a
schema-generated record before releasing task storage. Missing rows are ordinary
`found = false` data. Request cancellation removes result-delivery authority and
retains native storage until outstanding work drains. The demonstration uses
in-memory public data, not application persistence or a permission policy.

## Scope

The schema/query surface remains deliberately small. General query composition,
joins, migrations, transactions, durable application storage, connection pooling
and broader HTTP/application integration remain follow-ups under [database adapters](../../design/release-plan.md).
The first-party package takes API guidance from Drizzle; it does not embed a
JavaScript ORM or claim a complete Drizzle-compatible query builder.
