// Internal native build-unit planner. No application syntax or runtime state.
namespace native_units;
import std;

struct Route {
    key:           u8[..64] = [],
    compatibility: u8[..64] = [],
    eligible:      bool     = false,
}
struct Unit {
    id:      u8[..192] = [],
    members: i64[4]    = [0; 4],
    count:   i64       = 0,
}
struct Bucket { start: i64, end: i64, depth: i64 }
fn hex_digit(ch: u8) -> i64 {
    if ch >= '0' && ch <= '9' { return ch - '0'; }
    if ch >= 'a' && ch <= 'f' { return ch - 'a' + 10; }
    return -1;
}
fn valid_key(key: const u8[:]) -> bool {
    if key.len != 64 { return false; }
    for ch in key { if hex_digit(ch) < 0 { return false; } }
    return true;
}
fn key_bit(key: const u8[:], depth: i64) -> i64 {
    assert(depth >= 0 && depth < 256);
    return (hex_digit(key[depth / 4]) >> (3 - depth % 4)) & 1;
}
fn grouped_id(compatibility: const u8[:], key: const u8[:], depth: i64) -> u8[..192] {
    var result: u8[..192] = []; format(result, "unit_", compatibility, "_", depth, "_");
    result.append(key[..depth / 4]);
    let remaining = depth % 4;
    if remaining > 0 {
        let digit = hex_digit(key[depth / 4]) & (15 << (4 - remaining));
        result.push("0123456789abcdef"[digit]);
    }
    return result;
}
// Preconditions: canonical unique route keys and compatible-profile digests.
// A binary-prefix split touches only the affected bucket on insertion; it does
// not renumber later routes as global consecutive chunks would.
fn plan(routes: const Route[:], limit: i64 = 4) -> Unit[>..] {
    assert(limit >= 1 && limit <= 4);
    var order: i64[>..] = [];
    for route, index in routes {
        assert(valid_key(route.key));
        if route.eligible { assert(valid_key(route.compatibility)); }
        order.push(index);
    }
    sort(order) { a, b =>
        if routes[a].eligible != routes[b].eligible { !routes[a].eligible }
        else {
            let compatibility = compare(routes[a].compatibility, routes[b].compatibility);
            if compatibility != 0 { compatibility < 0 }
            else { compare(routes[a].key, routes[b].key) < 0 }
        }
    };
    var units: Unit[>..] = [];
    var at:    i64       = 0;
    while at < order.len {
        let first = routes[order[at]];
        if !first.eligible || limit == 1 {
            var unit = Unit {}; format(unit.id, "route_", first.key); unit.members[0] = order[at]; unit.count = 1;
            units.push(unit); at++; continue;
        }
        var end = at + 1;
        while end < order.len && routes[order[end]].eligible && routes[order[end]].compatibility == first.compatibility { end++; }
        var pending: Bucket[>..] = []; pending.push(Bucket { start: at, end: end, depth: 0 });
        while pending.len > 0 {
            let bucket = pending[pending.len - 1]; pending.resize(pending.len - 1);
            if bucket.end - bucket.start <= limit {
                var unit = Unit { id: grouped_id(first.compatibility, routes[order[bucket.start]].key, bucket.depth), count: bucket.end - bucket.start };
                for offset in unit.count { unit.members[offset] = order[bucket.start + offset]; }
                units.push(unit); continue;
            }
            var depth = bucket.depth;
            while depth < 256 && key_bit(routes[order[bucket.start]].key, depth) == key_bit(routes[order[bucket.end - 1]].key, depth) { depth++; }
            assert(depth < 256); // Canonical route keys are unique.
            var middle = bucket.start;
            while middle < bucket.end && key_bit(routes[order[middle]].key, depth) == 0 { middle++; }
            assert(middle > bucket.start && middle < bucket.end);
            pending.push(Bucket { start: middle, end: bucket.end, depth: depth + 1 });
            pending.push(Bucket { start: bucket.start, end: middle, depth: depth + 1 });
        }
        at = end;
    }
    return units;
}
