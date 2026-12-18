namespace customer_graph;
import std;
import json;
import graph;
import customer;

struct Quote { id: i32 = 0, subtotal: i64 = 0, fee: i64 = 0 }
struct View {
    selected: i32               = 1,
    profile:  customer::Profile = customer::Profile {},
    orders:   customer::Orders  = customer::Orders {},
    subtotal: i64               = 0,
    quote:    Quote             = Quote {},
    grand:    i64               = 0,
}
struct Model {
    graph:     graph::Graph                    = graph::Graph {},
    selected:  i32                             = 1,
    has_value: bool                            = false,
    visible:   View                            = View {},
    profile:   graph::Value<customer::Profile> = graph::Value<customer::Profile> { staged: customer::Profile {} },
    orders:    graph::Value<customer::Orders>  = graph::Value<customer::Orders> { staged: customer::Orders {} },
    subtotal:  graph::Value<i64>               = graph::Value<i64> { staged: 0 },
    quote:     graph::Value<Quote>             = graph::Value<Quote> { staged: Quote {} },
    grand:     graph::Value<i64>               = graph::Value<i64> { staged: 0 },
}

fn define(m: Model&) {
    if m.graph.count != 0 { return; }
    graph::add(m.graph, 0, true);    // 0 profile(selected)
    graph::add(m.graph, 0, true);    // 1 orders(selected), parallel with profile
    graph::add(m.graph, 2);          // 2 subtotal(orders)
    graph::add(m.graph, 4, true);    // 3 quote(selected, subtotal)
    graph::add(m.graph, 12);         // 4 grand_total(subtotal, quote)
    graph::add(m.graph, 19);         // 5 visible boundary(profile, orders, grand_total)
}
fn sum(o: const customer::Orders&) -> i64 {
    var total: i64 = 0;
    for i in o.count { total += o.amounts[i]; }
    return total;
}
fn evaluate(m: Model&, node: i32) {
    if node == 0 || node == 1 || node == 3 {
        var path: u8[>..] = [];
        if node == 3 { format(path, "/graph-api/quote/", m.selected, "/", m.subtotal.staged); }
        else { format(path, if node == 0 { "/customer-api/profile/" } else { "/customer-api/orders/" }, m.selected); }
        graph::request(m.graph, node, path);
    } else if node == 2 {
        m.subtotal.staged = sum(m.orders.staged);
        graph::ready(m.graph, node);
    } else if node == 4 {
        m.grand.staged = m.subtotal.staged + m.quote.staged.fee;
        graph::ready(m.graph, node);
    } else {
        // Publish once at the boundary. Candidate values never escape halfway through.
        m.visible = View { selected: m.selected, profile: m.profile.staged, orders: m.orders.staged,
            subtotal: m.subtotal.staged, quote: m.quote.staged, grand: m.grand.staged };
        m.has_value = true;
        graph::ready(m.graph, node);
    }
}
fn decode(m: Model&, node: i32, body: const u8[:]) -> bool {
    if node == 0 {
        let value, ok = customer::decode_profile(body, m.selected);
        if ok { m.profile.staged = value; }
        return ok;
    }
    if node == 1 {
        let value, ok = customer::decode_orders(body, m.selected);
        if ok { m.orders.staged = value; }
        return ok;
    }
    var nodes:   json::Node[>..] = [];
    var scratch: u8[>..]         = [];
    let root, error = json::parse(body, nodes, scratch);
    let id, id_ok = json::as_i64(json::member(root, "id"));
    let subtotal, subtotal_ok = json::as_i64(json::member(root, "subtotal"));
    let fee, fee_ok = json::as_i64(json::member(root, "fee"));
    if root == null || !id_ok || id != m.selected || !subtotal_ok || subtotal != m.subtotal.staged ||
        !fee_ok || fee < 0 || fee > 1000000000 { return false; }
    m.quote.staged = Quote { id: id as i32, subtotal: subtotal, fee: fee };
    return true;
}
fn select(m: Model&, id: i32, refresh: bool = false) -> bool {
    if id < 1 || id > 4 || !m.graph.active { return false; }
    if !refresh && m.selected == id && (m.graph.pending || m.has_value) { return false; }
    define(m);
    if !graph::begin(m.graph) { return false; }
    m.selected = id;
    graph::drive(m, evaluate);
    return true;
}
fn receive(m: Model&, scope: i32, epoch: i32, node: i32, status: i32, body: const u8[:]) -> bool {
    return graph::complete(m, scope, epoch, node, status, body, decode, evaluate);
}
fn valid(v: const View&) -> bool {
    return customer::profile_valid(v.profile) && customer::orders_valid(v.orders) &&
        v.selected == v.profile.id && v.selected == v.orders.id && v.selected == v.quote.id &&
        v.subtotal == sum(v.orders) && v.subtotal == v.quote.subtotal &&
        v.quote.fee >= 0 && v.quote.fee <= 1000000000 && v.grand == v.subtotal + v.quote.fee;
}

// An independent resource in the same page module/request, to exercise scope isolation.
struct Probe {
    graph: graph::Graph = graph::Graph { scope: 2 },
    value: i64          = 7,
}
fn probe_evaluate(p: Probe&, node: i32) { graph::request(p.graph, node, "/graph-api/probe"); }
fn probe_decode(p: Probe&, node: i32, body: const u8[:]) -> bool {
    let value, ok = parse_int(body);
    if ok && value == 9 { p.value = value; return true; }
    return false;
}
fn probe_start(p: Probe&) -> bool {
    if p.graph.count == 0 { graph::add(p.graph, 0, true); }
    if !graph::begin(p.graph) { return false; }
    graph::drive(p, probe_evaluate);
    return true;
}
fn probe_receive(p: Probe&, scope: i32, epoch: i32, node: i32, status: i32, body: const u8[:]) -> bool {
    return graph::complete(p, scope, epoch, node, status, body, probe_decode, probe_evaluate);
}
struct Snapshot { magic: u32 = 0x47414731, version: u32 = 1, view: View = View {}, probe: i64 = 7 }
