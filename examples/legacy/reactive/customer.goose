// Shared native/Wasm model and typed decoders. No worker or callback orchestration.
namespace customer;
import std;
import json;
import tasks;

struct Profile { id: i32 = 0, name_len: u32 = 0, name: u8[32] = [0; 32] }
struct Orders { id: i32 = 0, count: u32 = 0, amounts: i64[4] = [0; 4] }
struct Model {
    selected: i32                          = 1,
    data:     tasks::Pair<Profile, Orders> = tasks::empty(Profile {}, Orders {}),
}
struct Snapshot {
    magic:    u32     = 0x47524331,
    version:  u32     = 1,
    selected: i32     = 1,
    profile:  Profile = Profile {},
    orders:   Orders  = Orders {},
}

fn select(m: Model&, id: i32, refresh: bool = false) -> bool {
    if !m.data.active || id < 1 || id > 4 { return false; }
    if !refresh && m.selected == id && (m.data.pending || m.data.has_value) { return false; }
    m.selected = id;
    var profile: u8[>..] = [];
    var orders:  u8[>..] = [];
    format(profile, "/customer-api/profile/", id);
    format(orders, "/customer-api/orders/", id);
    return tasks::load(m.data, profile, orders);
}

fn total(m: const Model&) -> i64 {
    var sum: i64 = 0;
    for i in m.data.second.count { sum += m.data.second.amounts[i]; }
    return sum;
}

fn profile_valid(p: const Profile&) -> bool { p.id >= 1 && p.id <= 4 && p.name_len > 0 && p.name_len <= 32 }
fn orders_valid(o: const Orders&) -> bool {
    if o.id < 1 || o.id > 4 || o.count > 4 { return false; }
    for i in o.count { if o.amounts[i] < 0 || o.amounts[i] > 1000000000 { return false; } }
    return true;
}

fn decode_profile(body: const u8[:], expected: i32) -> Profile, bool {
    var nodes:   json::Node[>..] = [];
    var scratch: u8[>..]         = [];
    let root, error = json::parse(body, nodes, scratch);
    let id, id_ok = json::as_i64(json::member(root, "id"));
    if root == null || !id_ok || id != expected { return Profile {}, false; }
    let name, name_ok = json::as_string(json::member(root, "name"));
    if !name_ok || name.len == 0 || name.len > 32 { return Profile {}, false; }
    var p = Profile { id: id as i32, name_len: name.len as u32 };
    copy_from(p.name[..name.len], name);
    return p, true;
}
fn decode_orders(body: const u8[:], expected: i32) -> Orders, bool {
    var nodes:   json::Node[>..] = [];
    var scratch: u8[>..]         = [];
    let root, error = json::parse(body, nodes, scratch);
    let id, id_ok = json::as_i64(json::member(root, "id"));
    if root == null || !id_ok || id != expected { return Orders {}, false; }
    var o = Orders { id: id as i32 };
    let count, count_ok = json::as_i64(json::member(root, "count"));
    if !count_ok || count < 0 || count > 4 { return Orders {}, false; }
    o.count = count as u32;
    for i in count {
        var key: u8[>..] = [];
        format(key, "amount", i);
        let value, ok = json::as_i64(json::member(root, key));
        if !ok || value < 0 || value > 1000000000 { return Orders {}, false; }
        o.amounts[i] = value;
    }
    return o, true;
}
fn receive(m: Model&, generation: i32, slot: i32, status: i32, body: const u8[:]) -> bool {
    return tasks::receive(m.data, generation, slot, status, m.selected, body, decode_profile, decode_orders);
}

fn snapshot(m: const Model&) -> Snapshot {
    assert(m.data.has_value && !m.data.pending && m.data.error == 0);
    Snapshot { selected: m.selected, profile: m.data.first, orders: m.data.second }
}
fn valid(s: const Snapshot&) -> bool {
    return s.magic == 0x47524331 && s.version == 1 && s.selected == s.profile.id &&
        s.selected == s.orders.id && profile_valid(s.profile) && orders_valid(s.orders);
}
fn restore(m: Model&, s: const Snapshot&) -> bool {
    if !valid(s) { return false; }
    m.selected = s.selected;
    tasks::seed(m.data, s.profile, s.orders);
    return true;
}
fn dispose(m: Model&) { tasks::dispose(m.data); }
