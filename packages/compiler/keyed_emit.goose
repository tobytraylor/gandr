namespace gs;
import std;
import common;
import lower;

fn storage_type(typ: i32) -> Text { if typ == OWNED_TEXT_TYPE || typ == STRING_TYPE { return store("av::Text"); } if typ < RECORD_BASE { return store("i64"); } return type_name(typ); }
fn zero_value(typ: i32) -> Text { if typ == OWNED_TEXT_TYPE || typ == STRING_TYPE { return store("av::Text{}"); } if typ < RECORD_BASE { return store("0"); } if typ >= ENUM_BASE { return imported_enum_zero(typ); } return cat(type_name(typ), store(" {}")); }
fn owner_active(owner: i64) -> Text {
    if owner < 0 { return store("true"); }
    return cat(store("s.g"), number(owner / 8), store(".active["), number(owner % 8), store("] == 1"));
}
fn emit_record_types(out: u8[>..]&) {
    for record, i in records {
        let typ = type_name(RECORD_BASE + i as i32); let list = type_name(LIST_BASE + i as i32);
        format(out, "struct ", view(typ), " {\n"); var p = record.fields.head;
        while p >= 0 { let member = nodes[edges[p].value]; format(out, "    ", view(member.text), ": ", view(storage_type(member.a as i32)), " = ", view(zero_value(member.a as i32)), ",\n"); p = edges[p].next; }
        format(out, "}\nstruct ", view(list), " { len: i64 = 0, items: ", view(typ), "[8] = [", view(typ), " {}; 8] }\n",
            "fn item_", view(record.name), "(xs: const ", view(list), "&, index: i64) -> ", view(typ), " { assert(index >= 0 && index < xs.len); return xs.items[index]; }\n",
            "fn valid_", view(typ), "(x: const ", view(typ), "&) -> bool { return true");
        p = record.fields.head;
        while p >= 0 {
            let member = nodes[edges[p].value];
            if member.a == STRING_TYPE { format(out, " && av::valid(x.", view(member.text), ")"); }
            if member.a == BOOL_TYPE { format(out, " && (x.", view(member.text), " == 0 || x.", view(member.text), " == 1)"); }
            if member.a >= ENUM_BASE { format(out, " && ", view(imported_enum_valid(member.a as i32, cat(store("x."), member.text)))); }
            if member.a >= RECORD_BASE && member.a < LIST_BASE { format(out, " && valid_", view(type_name(member.a as i32)), "(x.", view(member.text), ")"); }
            p = edges[p].next;
        }
        format(out, "; }\nfn valid_", view(list), "(x: const ", view(list), "&) -> bool {\n    if x.len < 0 || x.len > 8 { return false; }\n    for i in 8 { if !valid_", view(typ), "(x.items[i]) { return false; } } return true;\n}\n");
    }
    // Draft validation is emitted once per writable list source, not once per
    // keyed group. A source may have no For, or multiple For groups.
    for field, field_index in fields {
        if field.value.typ < LIST_BASE || field.value.typ >= ENUM_BASE { continue; }
        var checks: u8[>..] = [];
        for group, g in keyed_groups { if group.source.root == field_index { format(checks, " if !keys_group", g, "(x) { return false; }"); } }
        format(out, "fn valid_draft_", field_index, "(x: const ", view(type_name(field.value.typ)), "&) -> bool { if !valid_", view(type_name(field.value.typ)), "(x) { return false; }"); out.append(checks); out.append(" return true; }\n");
    }
    if keyed_groups.len > 0 { out.append("struct KeyedMeta { len: i64 = 0, active: i64[8] = [0; 8], generation: i64[8] = [0; 8], order: i64[8] = [-1; 8] }\n"); }
}
fn emit_group_functions(out: u8[>..]&) {
    for group, g in keyed_groups {
        let list = type_name(group.source.typ);
        if group.key_expr.len > 0 { format(out, "fn key_group", g, "(item: const ", view(type_name(group.typ)), "&) -> i64 { return ", view(group.key_expr), "; }\n"); }
        if group.key_type == STRING_TYPE {
            format(out, "fn keys_group", g, "(xs: const ", view(list), "&) -> bool {\n    if !valid_", view(list), "(xs) { return false; }\n    for i in xs.len { for j in i { if av::same(xs.items[i].", view(group.key), ", xs.items[j].", view(group.key), ") { return false; } } } return true;\n}\n");
        } else {
            if group.key_expr.len > 0 { format(out, "fn keys_group", g, "(xs: const ", view(list), "&) -> bool {\n    if !valid_", view(list), "(xs) { return false; }\n    for i in xs.len { for j in i { if key_group", g, "(xs.items[i]) == key_group", g, "(xs.items[j]) { return false; } } } return true;\n}\n"); }
            else { format(out, "fn keys_group", g, "(xs: const ", view(list), "&) -> bool {\n    if !valid_", view(list), "(xs) { return false; }\n    for i in xs.len { for j in i { if xs.items[i].", view(group.key), " == xs.items[j].", view(group.key), " { return false; } } } return true;\n}\n"); }
        }
        format(out, "fn valid_group", g, "(s: const State&) -> bool {\n    let xs = ", view(group.source.code), ";\n",
            "    if !keys_group", g, "(xs) || s.g", g, ".len != xs.len { return false; }\n    var seen: i64[8] = [0; 8];\n",
            "    for i in xs.len {\n        let slot = s.g", g, ".order[i];\n        if slot < 0 || slot >= 8 { return false; }\n",
            "        if seen[slot] != 0 || s.g", g, ".active[slot] != 1 || s.g", g, ".generation[slot] <= 0 { return false; }\n        seen[slot] = 1;\n");
        for item, slot in group.items { format(out, "        if slot == ", slot, " && s.v", item, " != xs.items[i] { return false; }\n"); }
        format(out, "    }\n    for slot in 8 {\n        if s.g", g, ".active[slot] != seen[slot] || s.g", g, ".generation[slot] < 0 || s.g", g, ".generation[slot] >= 9223372036854775807 { return false; }\n    }\n",
            "    for i in 8-xs.len { if s.g", g, ".order[xs.len+i] != -1 { return false; } } return true;\n}\n",
            "fn reconcile_group", g, "(s: State&) -> u64 {\n    let xs = ", view(group.source.code), ";\n    assert(keys_group", g, "(xs));\n",
            "    var next = s.g", g, "; next.len = xs.len; next.order = [-1; 8];\n    var retained: i64[8] = [0; 8]; var matched: i64[8] = [-1; 8];\n    var dirty: u64 = 0;\n",
            "    for i in xs.len {\n");
        for item, slot in group.items {
            if group.key_type == STRING_TYPE { format(out, "        if s.g", g, ".active[", slot, "] == 1 && av::same(s.v", item, ".", view(group.key), ", xs.items[i].", view(group.key), ") { matched[i] = ", slot, "; retained[", slot, "] = 1; }\n"); }
            else if group.key_expr.len > 0 { format(out, "        if s.g", g, ".active[", slot, "] == 1 && key_group", g, "(s.v", item, ") == key_group", g, "(xs.items[i]) { matched[i] = ", slot, "; retained[", slot, "] = 1; }\n"); }
            else { format(out, "        if s.g", g, ".active[", slot, "] == 1 && s.v", item, ".", view(group.key), " == xs.items[i].", view(group.key), " { matched[i] = ", slot, "; retained[", slot, "] = 1; }\n"); }
        }
        out.append("    }\n");
        for item, slot in group.items {
            format(out, "    if retained[", slot, "] == 0 { next.active[", slot, "] = 0;\n");
            for f, i in fields { if f.owner == g * 8 + slot { format(out, "        s.v", i, " = ", view(zero_value(f.value.typ)), ";\n"); } }
            out.append("    }\n");
        }
        out.append("    for i in xs.len {\n        var slot = matched[i]; let fresh = slot < 0;\n        if fresh {\n            for candidate in 8 { if next.active[candidate] == 0 { slot = candidate; break; } }\n            assert(slot >= 0 && next.generation[slot] < 9223372036854775806);\n            next.active[slot] = 1; next.generation[slot]++;\n        }\n        next.order[i] = slot;\n");
        for item, slot in group.items {
            format(out, "        if slot == ", slot, " {\n            if fresh || s.v", item, " != xs.items[i] { s.v", item, " = xs.items[i]; dirty |= ", (1 as u64) << item, "; }\n            if fresh {\n");
            for f, i in fields {
                if f.owner == g * 8 + slot && f.kind != ITEM { format(out, "                s.v", i, " = ", view(stored(f.value)), "; dirty |= ", (1 as u64) << i, ";\n"); }
            }
            out.append("            }\n        }\n");
        }
        format(out, "    }\n    s.g", g, " = next; return dirty;\n}\n");
        for row, slot in group.rows {
            format(out, "fn html_row", g, "_", slot, "(out: u8[>..]&, s: const State&) {\n",
                "    format(out, \"<template data-gs-row=\\\"", g, ":", slot, ":\", s.g", g, ".generation[", slot, "], \"\\\"></template>\");\n",
                view(row),
                "    format(out, \"<template data-gs-row-end=\\\"", g, ":", slot, ":\", s.g", g, ".generation[", slot, "], \"\\\"></template>\");\n}\n");
        }
        format(out, "fn html_group", g, "(out: u8[>..]&, s: const State&) {\n    for i in s.g", g, ".len { let slot = s.g", g, ".order[i];\n");
        for row, slot in group.rows { format(out, "        if slot == ", slot, " { html_row", g, "_", slot, "(out, s); }\n"); }
        out.append("    }\n}\n");
    }
}
fn emit_keyed_model_api(out: u8[>..]&) {
    out.append("fn group_len(s: const State&, group: i32) -> i64 {\n");
    for group, g in keyed_groups { format(out, "    if group == ", g, " { return s.g", g, ".len; }\n"); }
    out.append("    return 0;\n}\nfn group_slot(s: const State&, group: i32, index: i64) -> i64 {\n");
    for group, g in keyed_groups { format(out, "    if group == ", g, " && index >= 0 && index < s.g", g, ".len { return s.g", g, ".order[index]; }\n"); }
    out.append("    return -1;\n}\nfn group_generation(s: const State&, group: i32, slot: i64) -> i64 {\n    if slot < 0 || slot >= 8 { return 0; }\n");
    for group, g in keyed_groups { format(out, "    if group == ", g, " && s.g", g, ".active[slot] == 1 { return s.g", g, ".generation[slot]; }\n"); }
    out.append("    return 0;\n}\nfn group_key(s: const State&, group: i32, index: i64) -> i64 {\n    let slot = group_slot(s, group, index);\n");
    for group, g in keyed_groups {
        for item, i in group.items {
            if group.key_type == STRING_TYPE { format(out, "    if group == ", g, " && slot == ", i, " { assert(false); return 0; }\n"); }
            else if group.key_expr.len > 0 { format(out, "    if group == ", g, " && slot == ", i, " { return key_group", g, "(s.v", item, "); }\n"); }
            else { format(out, "    if group == ", g, " && slot == ", i, " { return s.v", item, ".", view(group.key), "; }\n"); }
        }
    }
    out.append("    return 0;\n}\n");
}
fn emit_keyed_client_storage(out: u8[>..]&) {
    if keyed_groups.len == 0 { return; }
    out.append("extern fn host_row_remove(group: i32, slot: i32, generation: i64);\nextern fn host_row_place(group: i32, slot: i32, generation: i64, before: i32, html: const u8[:]);\n");
    for group, g in keyed_groups { format(out, "var mounted", g, ": i64[8] = [0; 8];\n"); }
}
fn emit_keyed_resume(out: u8[>..]&) {
    for group, g in keyed_groups { format(out, "    for slot in 8 { if image[0].g", g, ".active[slot] == 1 { mounted", g, "[slot] = image[0].g", g, ".generation[slot]; } }\n"); }
}
fn emit_keyed_publish(out: u8[>..]&, module_name: Text) {
    for group, g in keyed_groups {
        format(out, "    if (dirty & ", group.source.deps, ") != 0 {\n",
            "        for slot in 8 {\n            if mounted", g, "[slot] != 0 && (s.g", g, ".active[slot] == 0 || mounted", g, "[slot] != s.g", g, ".generation[slot]) {\n",
            "                host_row_remove(", g, ", slot as i32, mounted", g, "[slot]); mounted", g, "[slot] = 0;\n            }\n        }\n",
            "        var before: i32 = -1;\n        for reverse in s.g", g, ".len {\n            let slot = s.g", g, ".order[s.g", g, ".len-1-reverse]; text.clear();\n",
            "            if mounted", g, "[slot] != s.g", g, ".generation[slot] {\n");
        for row, slot in group.rows { format(out, "                if slot == ", slot, " { ", view(module_name), "::html_row", g, "_", slot, "(text, s); }\n"); }
        format(out, "                mounted", g, "[slot] = s.g", g, ".generation[slot];\n            }\n",
            "            host_row_place(", g, ", slot as i32, mounted", g, "[slot], before, text); before = slot as i32;\n        }\n    }\n");
    }
}
