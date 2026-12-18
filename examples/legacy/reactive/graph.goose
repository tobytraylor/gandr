// Bounded, explicitly wired async DAG. Payloads remain typed in the application.
namespace graph;
import std;

extern fn graph_start(scope: i32, epoch: i32, node: i32, path: const u8[:]) -> bool;
extern fn graph_cancel(scope: i32);

const BLOCKED: i32 = 0;
const RUNNING: i32 = 1;
const READY:   i32 = 2;
const FAILED:  i32 = 3;
const SKIPPED: i32 = 4;
struct Node { deps: u32 = 0, state: i32 = BLOCKED, asynchronous: bool = false }
struct Graph {
    scope:   i32     = 1,
    epoch:   i32     = 0,
    active:  bool    = true,
    pending: bool    = false,
    error:   i32     = 0,
    count:   i32     = 0,
    nodes:   Node[8] = [Node {}; 8],
}
struct Value<T> { staged: T }

fn add(g: Graph&, deps: u32, asynchronous: bool = false) -> i32 {
    assert(g.count < 8 && g.epoch == 0);
    // References to earlier nodes only make cycles and unknown dependencies impossible.
    assert(deps < (1 as u32 << g.count));
    let id = g.count;
    g.nodes[id] = Node { deps: deps, asynchronous: asynchronous };
    g.count++;
    return id;
}
fn begin(g: Graph&) -> bool {
    if !g.active || g.scope < 1 || g.scope > 15 || g.count == 0 || g.epoch >= 1000000 { return false; }
    g.epoch++;
    g.pending = true;
    g.error = 0;
    for i in g.count { g.nodes[i].state = BLOCKED; }
    graph_cancel(g.scope);
    return true;
}
fn ready(g: Graph&, node: i32) { assert(g.nodes[node].state == RUNNING); g.nodes[node].state = READY; }
fn fail(g: Graph&, node: i32, error: i32) {
    assert(g.nodes[node].state == RUNNING);
    g.nodes[node].state = FAILED;
    if g.error == 0 { g.error = if error == 0 { 502 } else { error }; }
}
fn accepts(g: const Graph&, scope: i32, epoch: i32, node: i32) -> bool {
    return g.active && g.pending && scope == g.scope && epoch == g.epoch && node >= 0 && node < g.count &&
        g.nodes[node].asynchronous && g.nodes[node].state == RUNNING;
}
fn request(g: Graph&, node: i32, path: const u8[:]) {
    assert(g.nodes[node].asynchronous && g.nodes[node].state == RUNNING);
    if !graph_start(g.scope, g.epoch, node, path) { fail(g, node, 503); }
}
fn next(g: Graph&) -> i32 {
    if !g.active || !g.pending { return -1; }
    for i in g.count {
        if g.nodes[i].state != BLOCKED { continue; }
        var waiting = false;
        var failed = false;
        for j in i {
            if (g.nodes[i].deps & (1 as u32 << j)) == 0 { continue; }
            let state = g.nodes[j].state;
            if state == FAILED || state == SKIPPED { failed = true; }
            else if state != READY { waiting = true; }
        }
        if failed { g.nodes[i].state = SKIPPED; }
        else if !waiting { g.nodes[i].state = RUNNING; return i; }
    }
    var pending = false;
    for i in g.count { if g.nodes[i].state <= RUNNING { pending = true; } }
    g.pending = pending;
    return -1;
}

// Static function parameters are ordinary Goose, not captured runtime closures.
// Model has a `graph` field; Evaluate contains the typed node computations.
fn drive<Model, Evaluate>(m: Model&) {
    loop {
        let node = next(m.graph);
        if node < 0 { return; }
        Evaluate(m, node);
        assert(m.graph.nodes[node].asynchronous || m.graph.nodes[node].state != RUNNING);
    }
}
fn complete<Model, Decode, Evaluate>(m: Model&, scope: i32, epoch: i32, node: i32, status: i32, body: const u8[:]) -> bool {
    if !accepts(m.graph, scope, epoch, node) { return false; }
    if status != 200 { fail(m.graph, node, status); }
    else if body.len > 16384 { fail(m.graph, node, 413); }
    else if !Decode(m, node, body) { fail(m.graph, node, 422); }
    else { ready(m.graph, node); }
    drive(m, Evaluate);
    return true;
}
fn dispose(g: Graph&) {
    if !g.active { return; }
    g.active = false;
    g.pending = false;
    graph_cancel(g.scope);
}
