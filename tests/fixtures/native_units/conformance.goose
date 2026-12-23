import std;
import native_units from "../../../tools/native_units";
fn make_key(first: u8, second: u8 = '0') -> u8[..64] { var key: u8[..64] = []; key.push(first); key.push(second); for ignored in 62 { key.push('0'); } return key; }
fn main() {
    var routes: native_units::Route[>..] = [];
    for ch in "0123456789abcdef" { routes.push(native_units::Route { key: make_key(ch), compatibility: make_key('a'), eligible: true }); }
    let units = native_units::plan(routes); assert(units.len == 4);
    var seen: bool[16] = [false; 16];
    for unit in units { assert(unit.count == 4); for offset in unit.count { let member = unit.members[offset]; assert(!seen[member]); seen[member] = true; } }
    for value in seen { assert(value); }
    // Reverse input order: membership and identifiers stay unchanged.
    var reversed: native_units::Route[>..] = []; var i = routes.len; while i > 0 { i--; reversed.push(routes[i]); }
    let other = native_units::plan(reversed); assert(other.len == units.len);
    for unit, index in units { assert(unit.id == other[index].id); for offset in unit.count { assert(routes[unit.members[offset]].key == reversed[other[index].members[offset]].key); } }
    // One inserted route splits only its local prefix bucket.
    routes.push(native_units::Route { key: make_key('0', '8'), compatibility: make_key('a'), eligible: true });
    let changed = native_units::plan(routes); assert(changed.len == 5);
    for index in 1..units.len { var found = false; for unit in changed { if unit.id == units[index].id { found = true; assert(unit.count == 4); } } assert(found); }
    // Incompatible or ineligible routes never enter the original units.
    routes.push(native_units::Route { key: make_key('f', '8'), compatibility: make_key('b'), eligible: true });
    routes.push(native_units::Route { key: make_key('e', '8'), eligible: false });
    let mixed = native_units::plan(routes); assert(mixed.len == 7);
    for unit in mixed { for offset in unit.count { assert(routes[unit.members[offset]].eligible == routes[unit.members[0]].eligible); assert(routes[unit.members[offset]].compatibility == routes[unit.members[0]].compatibility); } }
    let serial = native_units::plan(routes, 1); assert(serial.len == routes.len); for unit in serial { assert(unit.count == 1); }
    var deep: native_units::Route[>..] = [];
    for ch in "012345" { var key = make_key('0'); key[63] = ch; deep.push(native_units::Route { key: key, compatibility: make_key('a'), eligible: true }); }
    let deep_units = native_units::plan(deep); assert(deep_units.len == 2);
    for unit in deep_units { assert(unit.count > 0 && unit.count <= 4); assert(unit.id.len <= 192); }
    let pairs = native_units::plan(routes, 2); var total: i64 = 0;
    for unit in pairs { assert(unit.count > 0 && unit.count <= 2); total += unit.count; }
    assert(total == routes.len);
    var empty: native_units::Route[>..] = []; assert(native_units::plan(empty).len == 0);
    assert(!native_units::valid_key("short")); assert(!native_units::valid_key("xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"));
    print("PASS deterministic native unit planner: bounds, partition, permutations, local insertion, incompatible and singleton fallback");
}
