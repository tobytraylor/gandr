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
            if member.a >= LIST_BASE && member.a < ENUM_BASE { format(out, " && valid_", view(type_name(member.a as i32)), "(x.", view(member.text), ")"); }
            if member.a >= RECORD_BASE && member.a < LIST_BASE { format(out, " && valid_", view(type_name(member.a as i32)), "(x.", view(member.text), ")"); }
            p = edges[p].next;
        }
        format(out, "; }\nfn valid_", view(list), "(x: const ", view(list), "&) -> bool {\n    if x.len < 0 || x.len > 8 { return false; }\n    for i in 8 { if !valid_", view(typ), "(x.items[i]) { return false; } } return true;\n}\n");
    }
    // Validate the proposed source before reconciliation can mutate row slots.
    for field, field_index in fields {
        if field.value.typ < RECORD_BASE || field.value.typ >= ENUM_BASE { continue; }
        format(out, "fn valid_draft_", field_index, "(x: const ", view(type_name(field.value.typ)), "&) -> bool { if !valid_", view(type_name(field.value.typ)), "(x) { return false; }");
        for group, g in keyed_groups {
            if group.source.root != field_index { continue; }
            let path = if group.source.member_path.len > 0 { cat(store("x."), group.source.member_path) } else { store("x") };
            format(out, " if !valid_tree_group", g, "(", view(path), ") { return false; }");
        }
        out.append(" return true; }\n");
    }
    if keyed_groups.len > 0 { out.append(if nested_keyed() { "struct KeyedMeta { len: i64 = 0, parent_generation: i64 = 0, active: i64[8] = [0; 8], generation: i64[8] = [0; 8], order: i64[8] = [-1; 8] }\n" } else { "struct KeyedMeta { len: i64 = 0, active: i64[8] = [0; 8], generation: i64[8] = [0; 8], order: i64[8] = [-1; 8] }\n" }); }
}
fn emit_group_functions(out: u8[>..]&) {
    // All specialized slots render the same authored item view. Follow slot
    // zero's typed member paths for each proposed parent item, without setup.
    for group, g in keyed_groups {
        format(out, "fn valid_tree_group", g, "(xs: const ", view(type_name(group.source.typ)), "&) -> bool { if !keys_group", g, "(xs) { return false; }\n");
        var children = false;
        for child, c in keyed_groups { if child.parent_owner == g * LIST_CAPACITY && child.source.root == group.items[0] && child.source.member_path.len > 0 { children = true; } }
        if children {
            format(out, "    for i in xs.len { let item:const ", view(type_name(group.typ)), "& = xs.items[i];\n");
            for child, c in keyed_groups {
                if child.parent_owner == g * LIST_CAPACITY && child.source.root == group.items[0] && child.source.member_path.len > 0 { format(out, "        if !valid_tree_group", c, "(item.", view(child.source.member_path), ") { return false; }\n"); }
            }
            out.append("    }\n");
        }
        out.append("    return true; }\n");
    }

    for group, g in keyed_groups {
        let list = type_name(group.source.typ);
        let cap = number(group.capacity);
        let parent_slot = if group.parent_owner >= 0 { group.parent_owner % LIST_CAPACITY } else { -1 };
        let parent_group = if group.parent_owner >= 0 { group.parent_owner / LIST_CAPACITY } else { -1 };
        let parent_generation = if group.parent_owner >= 0 { cat(store("s.g"), number(parent_group), store(".generation["), number(parent_slot), store("]")) } else { Text {} };
        var parent_guard: Text = Text {}; var parent_reconcile_guard: Text = Text {};
        if group.parent_owner >= 0 {
            var inactive: u8[>..] = [];
            format(inactive, "    if !(", view(owner_active(group.parent_owner)), ") { if s.g", g, ".len != 0 || s.g", g, ".parent_generation != 0 { return false; } for slot in 8 { if s.g", g, ".active[slot] != 0 || s.g", g, ".order[slot] != -1 || s.g", g, ".generation[slot] < 0 || s.g", g, ".generation[slot] >= 9223372036854775807 { return false; } if slot >= ", view(cap), " && s.g", g, ".generation[slot] != 0 { return false; } } return true; }\n");
            let guard_a = store(inactive);
            let guard_b = cat(store("    if s.g"), number(g), store(".parent_generation != "), parent_generation, store(" { return false; }\n")); parent_guard = cat(guard_a, guard_b);
            let reconcile_a = cat(store("    if !("), owner_active(group.parent_owner), store(") { reset_group"), number(g), store("(s, 0); return 0; }\n"));
            let reconcile_b = cat(cat(store("    if s.g"), number(g), store(".parent_generation != "), parent_generation), cat(store(" { reset_group"), number(g), store("(s, "), parent_generation, store("); }\n"))); parent_reconcile_guard = cat(reconcile_a, reconcile_b);
        }
        if group.parent_owner < 0 && nested_keyed() { parent_guard = cat(store("    if s.g"), number(g), store(".parent_generation != 0 { return false; }\n")); }
        let html_guard = if group.parent_owner >= 0 { cat(store("    if !("), owner_active(group.parent_owner), store(") { return; }\n")) } else { Text {} };
        if group.key_expr.len > 0 { format(out, "fn key_group", g, "(item: const ", view(type_name(group.typ)), "&) -> i64 { return ", view(group.key_expr), "; }\n"); }
        if group.key_type == STRING_TYPE {
            format(out, "fn keys_group", g, "(xs: const ", view(list), "&) -> bool {\n    if !valid_", view(list), "(xs) || xs.len > ", view(cap), " { return false; }\n    for i in xs.len { for j in i { if av::same(xs.items[i].", view(group.key), ", xs.items[j].", view(group.key), ") { return false; } } } return true;\n}\n");
        } else {
            if group.key_expr.len > 0 { format(out, "fn keys_group", g, "(xs: const ", view(list), "&) -> bool {\n    if !valid_", view(list), "(xs) || xs.len > ", view(cap), " { return false; }\n    for i in xs.len { for j in i { if key_group", g, "(xs.items[i]) == key_group", g, "(xs.items[j]) { return false; } } } return true;\n}\n"); }
            else { format(out, "fn keys_group", g, "(xs: const ", view(list), "&) -> bool {\n    if !valid_", view(list), "(xs) || xs.len > ", view(cap), " { return false; }\n    for i in xs.len { for j in i { if xs.items[i].", view(group.key), " == xs.items[j].", view(group.key), " { return false; } } } return true;\n}\n"); }
        }
        if group.parent_owner >= 0 { format(out, "fn reset_group", g, "(s: State&, parent_generation: i64) { var next = s.g", g, "; next.len = 0; next.active = [0; 8]; next.order = [-1; 8]; next.parent_generation = parent_generation; s.g", g, " = next; }\n"); }
        format(out, "fn valid_group", g, "(s: const State&) -> bool {\n    let xs = ", view(group.source.code), ";\n",
            "    if xs.len > ", view(cap), " || !keys_group", g, "(xs) { return false; }\n", view(parent_guard), "    if s.g", g, ".len != xs.len { return false; }\n    var seen: i64[8] = [0; 8];\n",
            "    for i in xs.len {\n        let slot = s.g", g, ".order[i];\n        if slot < 0 || slot >= ", view(cap), " { return false; }\n",
            "        if seen[slot] != 0 || s.g", g, ".active[slot] != 1 || s.g", g, ".generation[slot] <= 0 { return false; }\n        seen[slot] = 1;\n");
        for item, slot in group.items { if slot < group.capacity { format(out, "        if slot == ", slot, " && s.v", item, " != xs.items[i] { return false; }\n"); } }
        format(out, "    }\n    for slot in ", view(cap), " {\n        if s.g", g, ".active[slot] != seen[slot] || s.g", g, ".generation[slot] < 0 || s.g", g, ".generation[slot] >= 9223372036854775807 { return false; }\n    }\n",
            "    for i in 8-", view(cap), " { if s.g", g, ".active[", view(cap), "+i] != 0 || s.g", g, ".generation[", view(cap), "+i] != 0 { return false; } }\n    for i in 8-xs.len { if s.g", g, ".order[xs.len+i] != -1 { return false; } } return true;\n}\n",
            "fn reconcile_group", g, "(s: State&) -> u64 {\n", view(parent_reconcile_guard), "    let xs = ", view(group.source.code), ";\n    assert(keys_group", g, "(xs));\n",
            "    var next = s.g", g, "; next.len = xs.len; next.order = [-1; 8];\n    var retained: i64[8] = [0; 8]; var matched: i64[8] = [-1; 8];\n    var dirty: u64 = 0;\n",
            "    for i in xs.len {\n");
        for item, slot in group.items { if slot < group.capacity {
            if group.key_type == STRING_TYPE { format(out, "        if s.g", g, ".active[", slot, "] == 1 && av::same(s.v", item, ".", view(group.key), ", xs.items[i].", view(group.key), ") { matched[i] = ", slot, "; retained[", slot, "] = 1; }\n"); }
            else if group.key_expr.len > 0 { format(out, "        if s.g", g, ".active[", slot, "] == 1 && key_group", g, "(s.v", item, ") == key_group", g, "(xs.items[i]) { matched[i] = ", slot, "; retained[", slot, "] = 1; }\n"); }
            else { format(out, "        if s.g", g, ".active[", slot, "] == 1 && s.v", item, ".", view(group.key), " == xs.items[i].", view(group.key), " { matched[i] = ", slot, "; retained[", slot, "] = 1; }\n"); }
        } }
        out.append("    }\n");
        for item, slot in group.items { if slot < group.capacity {
            format(out, "    if retained[", slot, "] == 0 { next.active[", slot, "] = 0;\n");
            for f, i in fields { if f.owner == g * 8 + slot { format(out, "        s.v", i, " = ", view(zero_value(f.value.typ)), "; dirty |= ", (1 as u64) << i, ";\n"); } }
            out.append("    }\n");
        } }
        format(out, "    for i in xs.len {\n        var slot = matched[i]; let fresh = slot < 0;\n        if fresh {\n            for candidate in ", view(cap), " { if next.active[candidate] == 0 { slot = candidate; break; } }\n            assert(slot >= 0 && next.generation[slot] < 9223372036854775806);\n            next.active[slot] = 1; next.generation[slot]++;\n        }\n        next.order[i] = slot;\n");
        for item, slot in group.items { if slot < group.capacity {
            format(out, "        if slot == ", slot, " {\n            if fresh || s.v", item, " != xs.items[i] { s.v", item, " = xs.items[i]; dirty |= ", (1 as u64) << item, "; }\n            if fresh {\n");
            for child, child_id in keyed_groups { if child.parent_owner == g * LIST_CAPACITY + slot { format(out, "                reset_group", child_id, "(s, next.generation[slot]);\n"); } }
            for f, i in fields {
                if f.owner == g * 8 + slot && f.kind != ITEM { format(out, "                s.v", i, " = ", view(stored(f.value)), "; dirty |= ", (1 as u64) << i, ";\n"); }
            }
            out.append("            }\n        }\n");
        } }
        format(out, "    }\n    s.g", g, " = next; return dirty;\n}\n");
        for row, slot in group.rows { if slot < group.capacity {
            format(out, "fn html_row", g, "_", slot, "(out: u8[>..]&, s: const State&, include_nested: bool) {\n",
                "    format(out, \"<template data-gs-row=\\\"", g, ":", slot, ":\", s.g", g, ".generation[", slot, "], \"\\\"></template>\");\n",
                view(row),
                "    format(out, \"<template data-gs-row-end=\\\"", g, ":", slot, ":\", s.g", g, ".generation[", slot, "], \"\\\"></template>\");\n}\n");
        } }
        format(out, "fn html_group", g, "(out: u8[>..]&, s: const State&, include_nested: bool) {\n", view(html_guard), if group.parent_owner >= 0 { "    if !include_nested { return; }\n" } else { "" }, "    for i in s.g", g, ".len { let slot = s.g", g, ".order[i];\n");
        for row, slot in group.rows { if slot < group.capacity { format(out, "        if slot == ", slot, " { html_row", g, "_", slot, "(out, s, include_nested); }\n"); } }
        out.append("    }\n}\n");
    }
}
fn emit_keyed_model_api(out: u8[>..]&) {
    out.append("fn group_len(s: const State&, group: i32) -> i64 {\n");
    for group, g in keyed_groups { format(out, "    if group == ", g, " { return s.g", g, ".len; }\n"); }
    out.append("    return 0;\n}\nfn group_slot(s: const State&, group: i32, index: i64) -> i64 {\n");
    for group, g in keyed_groups { format(out, "    if group == ", g, " && index >= 0 && index < s.g", g, ".len { return s.g", g, ".order[index]; }\n"); }
    out.append("    return -1;\n}\nfn group_generation(s: const State&, group: i32, slot: i64) -> i64 {\n    if slot < 0 || slot >= 8 { return 0; }\n");
    for group, g in keyed_groups { format(out, "    if group == ", g, " && slot >= 0 && slot < ", view(number(group.capacity)), " && s.g", g, ".active[slot] == 1 { return s.g", g, ".generation[slot]; }\n"); }
    out.append("    return 0;\n}\nfn group_key(s: const State&, group: i32, index: i64) -> i64 {\n    let slot = group_slot(s, group, index);\n");
    for group, g in keyed_groups {
        for item, i in group.items { if i < group.capacity {
            if group.key_type == STRING_TYPE { format(out, "    if group == ", g, " && slot == ", i, " { assert(false); return 0; }\n"); }
            else if group.key_expr.len > 0 { format(out, "    if group == ", g, " && slot == ", i, " { return key_group", g, "(s.v", item, "); }\n"); }
            else { format(out, "    if group == ", g, " && slot == ", i, " { return s.v", item, ".", view(group.key), "; }\n"); }
        } }
    }
    out.append("    return 0;\n}\n");
}
fn emit_keyed_client_storage(out: u8[>..]&) {
    if keyed_groups.len == 0 { return; }
    out.append("extern fn host_row_remove(group: i32, slot: i32, generation: i64);\nextern fn host_row_place(group: i32, slot: i32, generation: i64, before: i32, html: const u8[:]);\n");
    for group, g in keyed_groups { format(out, "var mounted", g, ": i64[8] = [0; 8];\n"); }
}
fn emit_keyed_resume(out: u8[>..]&) {
    for group, g in keyed_groups { format(out, "    for slot in ", view(number(group.capacity)), " { if image[0].g", g, ".active[slot] == 1 { mounted", g, "[slot] = image[0].g", g, ".generation[slot]; } }\n"); }
}
fn emit_keyed_publish_phase(out: u8[>..]&, module_name: Text, nested: bool, placing: bool) {
    for group, g in keyed_groups {
        if (group.parent_owner >= 0 && !nested) || (group.parent_owner < 0 && nested) { continue; }
        let cap = number(group.capacity);
        if !placing {
            format(out, "    if (dirty & ", group.source.deps, ") != 0 {\n        for slot in ", view(cap), " {\n            if mounted", g, "[slot] != 0 && (s.g", g, ".active[slot] == 0 || mounted", g, "[slot] != s.g", g, ".generation[slot]) {\n                host_row_remove(", g, ", slot as i32, mounted", g, "[slot]); mounted", g, "[slot] = 0;\n            }\n        }\n    }\n");
        } else {
            format(out, "    if (dirty & ", group.source.deps, ") != 0 {\n        var before: i32 = -1;\n        for reverse in s.g", g, ".len {\n            let slot = s.g", g, ".order[s.g", g, ".len-1-reverse]; text.clear();\n            if mounted", g, "[slot] != s.g", g, ".generation[slot] {\n");
            for row, slot in group.rows { if slot < group.capacity { format(out, "                if slot == ", slot, " { ", view(module_name), "::html_row", g, "_", slot, "(text, s, false); }\n"); } }
            format(out, "                mounted", g, "[slot] = s.g", g, ".generation[slot];\n            }\n            host_row_place(", g, ", slot as i32, mounted", g, "[slot], before, text); before = slot as i32;\n        }\n    }\n");
        }
    }
}
fn emit_keyed_publish(out: u8[>..]&, module_name: Text) {
    emit_keyed_publish_phase(out, module_name, true, false);
    emit_keyed_publish_phase(out, module_name, false, false);
    emit_keyed_publish_phase(out, module_name, false, true);
    emit_keyed_publish_phase(out, module_name, true, true);
}
