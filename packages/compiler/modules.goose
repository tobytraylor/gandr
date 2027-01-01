namespace gs;
// Editor worker overlays are empty in ordinary builds.
var module_overlays: Text[>..] = [];
import sha256;

fn module_fail(code: const u8[:], repair: const u8[:], message: const u8[:], pos: i64 = -1) {
    hint_code(code, repair); fail(message, pos);
}

// Project-local GSX module graph. Imports affect compilation inputs and
// source provenance; all declarations still use the existing compiler
// namespace until an explicit export system is designed.
fn module_dir(path: const u8[:]) -> const u8[:] {
    var end: i64 = path.len;
    while end > 0 { if path[end - 1] == '/' { break; } end--; }
    return path[..end];
}
fn module_import_path_fail(owner: Text, import_pos: i64, message: const u8[:], repair: const u8[:]) {
    // Earlier imports can replace the shared source. Restore the actual
    // importer only on failure; successful resolution needs no extra read.
    if owner.len > 0 && import_pos >= 0 { load_source(view(owner)); }
    module_fail("GANDR-M018", repair, message, if owner.len > 0 { import_pos } else { -1 });
}
fn module_identity_fail(owner: Text, import_pos: i64, code: const u8[:], repair: const u8[:], message: const u8[:]) {
    // Scanning a child temporarily replaces the shared source. Restore the
    // authored importer only on this failure path so the location is useful.
    if owner.len > 0 && import_pos >= 0 { load_source(view(owner)); }
    module_fail(code, repair, message, if owner.len > 0 { import_pos } else { -1 });
}
fn module_import_join(edge: ModuleImport) -> Text {
    let raw = view(edge.path);
    if raw.len > 0 && raw[0] == '/' {
        module_import_path_fail(edge.owner, edge.path_pos, "GSX module imports must be relative project paths", "use a project-local helper path instead of an absolute filesystem path");
    }
    return module_join(edge.owner, edge.path);
}
fn module_join(owner: Text, imported: Text) -> Text {
    let raw = view(imported);
    if raw.len > 0 && raw[0] == '/' { fail("GSX module imports must be relative project paths"); }
    var path: u8[>..] = [];
    path.append(module_dir(view(owner))); path.append(raw);
    // Keep the graph identity stable for the common relative spelling. A
    // later package resolver can add full `..` normalization and package
    // roots; this slice deliberately remains project-local.
    var normalized: u8[>..] = []; var i: i64 = 0;
    if path.len > 0 && path[0] == '/' { normalized.push('/'); i = 1; }
    while i < path.len {
        let start = i; while i < path.len && path[i] != '/' { i++; }
        let segment = path[start..i];
        if segment == "." {}
        else if segment == ".." {
            while normalized.len > 1 && normalized[normalized.len - 1] == '/' { normalized.resize(normalized.len - 1); }
            while normalized.len > 0 && normalized[normalized.len - 1] != '/' { normalized.resize(normalized.len - 1); }
            if normalized.len > 0 && normalized[normalized.len - 1] == '/' { normalized.resize(normalized.len - 1); }
            if i < path.len && normalized.len > 0 { normalized.push('/'); }
        } else {
            normalized.append(segment);
            if i < path.len { normalized.push('/'); }
        }
        if i < path.len { i++; }
    }
    return store(normalized);
}
fn module_index(paths: const Text[>..]&, path: Text) -> i64 {
    for prior, i in paths { if same(prior, path) { return i; } }
    return -1;
}
fn resource_alias_for(owner: Text, alias: Text) -> bool {
    for prior, i in resource_adapter_aliases { if same(prior, alias) && same(resource_adapter_owners[i], owner) { return true; } }
    return false;
}
// Resource signatures precede component bodies. Reuse their parser before
// resolving imports, without feeding raw GSX child text to an expression lexer.
fn collect_resource_aliases(owner: Text, start: i64) {
    let saved = position; position = start;
    loop {
        if eat("struct") {
            take_name(); take("{"); var depth: i64 = 1;
            while depth > 0 {
                let item = token();
                if item.kind == 0 && eq(item.value, "<eof>") { fail("unclosed record declaration", item.pos); }
                if item.kind == 0 && eq(item.value, "{") { depth++; }
                else if item.kind == 0 && eq(item.value, "}") { depth--; }
            }
            eat(";"); continue;
        }
        if !eat("resource") { break; }
        take_name(); take("{");
        while !eat("}") {
            let operation = take_name();
            if !eq(operation, "issuer") && !eq(operation, "inspect") && !eq(operation, "consume") && !eq(operation, "cleanup") { fail("resource contracts require issuer, inspect, consume or cleanup declarations", position); }
            let signature = resource_operation();
            resource_adapter_aliases.push(signature.module); resource_adapter_owners.push(owner);
        }
    }
    position = saved;
}
fn imported_enum_type(name: Text) -> i32 {
    for item, index in imported_enum_names {
        if same(item, name) { return (ENUM_BASE + index) as i32; }
    }
    return -1;
}
fn imported_record_type(name: Text) -> i32 {
    for item in imported_records {
        if same(item.name, name) { return item.typ; }
    }
    return -1;
}
fn validate_imported_parameter_names(names: const Text[>..]&, positions: const i64[>..]&) {
    if names.len < 2 { return; }
    var order: i64[>..] = [];
    for i in names.len { order.push(i); }
    sort(order) { a, b =>
        let ordering = compare(view(names[a]), view(names[b]));
        if ordering < 0 { true } else if ordering > 0 { false } else { positions[a] < positions[b] }
    };
    var duplicate = -1; var duplicate_position: i64 = 9223372036854775807;
    for i in order.len - 1 {
        if same(names[order[i]], names[order[i + 1]]) && positions[order[i + 1]] < duplicate_position {
            duplicate = order[i + 1]; duplicate_position = positions[duplicate];
        }
    }
    if duplicate >= 0 {
        var message: u8[>..] = []; format(message, "duplicate imported parameter name ", view(names[duplicate]));
        module_fail("GANDR-M008", "rename each imported parameter so its name is unique", message, duplicate_position);
    }
}
fn parse_imported_parameters() -> i32 {
    var names: Text[>..] = []; var positions: i64[>..] = []; var arity: i32 = 0;
    if !eat(")") {
        loop {
            let parameter_name = take_name(); names.push(parameter_name); positions.push(position - parameter_name.len);
            take(":"); imported_parameter_types.push(imported_type()); arity++;
            if eat(")") { break; }
            take(",");
        }
    }
    validate_imported_parameter_names(names, positions); return arity;
}
// Keep imported enum declaration order (and therefore ordinal ABI) intact, but
// validate member names through a sorted ephemeral ID list. The original body
// is reparsed only after a duplicate is found to report the repeated token's
// source position.
fn validate_imported_enum_members(members: List, qualified: Text, body_start: i64, imported: bool = true) {
    if members.count < 2 { return; }
    var ids: i64[>..] = [];
    var edge = members.head;
    while edge >= 0 { ids.push(edges[edge].value); edge = edges[edge].next; }
    sort(ids) { a, b =>
        let left = imported_members[a]; let right = imported_members[b];
        let ordering = compare(view(left.name), view(right.name));
        if ordering != 0 { ordering < 0 } else { left.value < right.value }
    };
    var duplicate = -1;
    for i in ids.len - 1 {
        if same(imported_members[ids[i]].name, imported_members[ids[i + 1]].name) &&
            (duplicate < 0 || imported_members[ids[i + 1]].value < imported_members[ids[duplicate]].value) { duplicate = i + 1; }
    }
    if duplicate < 0 { return; }
    let repeated = imported_members[ids[duplicate]].name; let saved = position; position = body_start; take("{"); var ordinal: i64 = 0;
    while !eat("}") {
        let member_pos = peek().pos; let member = take_name();
        if same(cat(qualified, store("."), member), repeated) && ordinal == imported_members[ids[duplicate]].value {
            position = saved;
            if imported { module_fail("GANDR-M008", "declare each enum member once; remove or rename the repeated member", "duplicate imported enum member", member_pos); }
            error(cat(store("duplicate enum member "), repeated), member_pos);
        }
        ordinal++; if eat(",") { continue; }
    }
    position = saved;
}
// Server-only nominal packages share the type table with portable imports,
// but their values must not leak into a browser/shared expression.
fn imported_type_is_server_private(typ: i32) -> bool {
    if async_server_module_start < 0 { return false; }
    var qualified = Text {};
    if typ >= RECORD_BASE && typ < LIST_BASE {
        for record in imported_records { if record.typ == typ { qualified = record.name; break; } }
    } else if typ >= ENUM_BASE {
        for enum_type in imported_enums { if enum_type.typ == typ { if enum_type.server_only { return true; } qualified = enum_type.name; break; } }
    }
    if qualified.len == 0 { return false; }
    for module, index in imported_modules {
        let alias = view(module.alias);
        let qualified_view = view(qualified);
        if qualified_view.len > alias.len + 2 && qualified_view[..alias.len] == alias && qualified_view[alias.len..alias.len + 2] == "::" {
            return index >= async_server_module_start;
        }
    }
    return false;
}
fn imported_record_has_text(typ: i32) -> bool {
    for item in imported_records {
        if item.typ != typ { continue; }
        for cap in item.text_caps { if cap > 0 { return true; } }
    }
    return false;
}
fn imported_record_has_nested(typ: i32) -> bool {
    if typ < RECORD_BASE || typ >= LIST_BASE { return false; }
    let record = records[typ - RECORD_BASE]; var field = record.fields.head;
    while field >= 0 {
        if nodes[edges[field].value].a >= RECORD_BASE && nodes[edges[field].value].a < LIST_BASE { return true; }
        field = edges[field].next;
    }
    return false;
}
// Empty imported enums have no representable ordinal. Keep declarations valid
// in ordinary Goose metadata, but reject them when a frame profile would put
// the enum (or a record containing it) on a GSX signature.
recursive fn imported_type_has_empty_enum(typ: i32) -> bool {
    if typ >= ENUM_BASE {
        let index = typ - ENUM_BASE;
        return index >= 0 && index < imported_enums.len && imported_enums[index].members.head < 0;
    }
    if typ >= RECORD_BASE && typ < LIST_BASE {
        let record = records[typ - RECORD_BASE]; var field = record.fields.head;
        while field >= 0 {
            if imported_type_has_empty_enum(nodes[edges[field].value].a as i32) { return true; }
            field = edges[field].next;
        }
    }
    return false;
}
fn imported_type(result: bool = false) -> i32 {
    let type_pos = peek().pos; let first = take_name();
    if same(first, store("const")) { if result { module_fail("GANDR-M001", "return owned bounded text as u8[>..]", "imported Goose results cannot be const slices", type_pos); } let next = take_name(); if !same(next, store("u8")) { module_fail("GANDR-M002", "declare text parameters as const u8[:]", "imported Goose const parameters must be const u8 slices", type_pos); } take("["); take(":"); take("]"); return STRING_TYPE; }
    if same(first, store("i64")) { return INT_TYPE; }
    if same(first, store("bool")) { return BOOL_TYPE; }
    if same(first, store("u8")) { if !result { module_fail("GANDR-M002", "declare text parameters as const u8[:]", "imported text parameters must be const u8[:]", type_pos); } take("["); take(">"); take("."); take("."); take("]"); return STRING_TYPE; }
    let enum_type = imported_enum_type(cat(imported_module_alias, store("::"), first));
    if enum_type >= 0 {
        if (async_mode || async_view_mode || actions_mode) && imported_type_has_empty_enum(enum_type) { module_fail("GANDR-M004", "declare at least one enum member or keep the unrepresentable enum outside a GSX frame signature", "empty imported enum cannot be used in an async, async-view or action signature", type_pos); }
        return enum_type;
    }
    let qualified = cat(imported_module_alias, store("::"), first); let record_type = imported_record_type(qualified);
    if record_type >= 0 {
        if (async_mode || async_view_mode || actions_mode) && imported_type_has_empty_enum(record_type) { module_fail("GANDR-M004", "declare at least one enum member or keep the unrepresentable enum outside a GSX frame signature", "imported record contains an empty enum and cannot be used in an async, async-view or action signature", type_pos); }
        return record_type;
    }
    var message: u8[>..] = []; format(message, "unsupported imported Goose type: ", view(first)); hint_code("GANDR-M004", "use i64, bool, a fieldless enum, bounded text, or a supported flat record argument/result"); fail(message, type_pos); return INT_TYPE;
}
// Goose permits nested block comments. This trivia belongs to the imported
// body, which is compiled by Goose; do not interpret its contents as GSX names
// or braces. Keep the imported-body M005 diagnostic rather than using the
// generic code-trivia error from token().
fn skip_imported_block_comment(opening: i64) {
    position++; var depth: i64 = 1;
    while position < source.len {
        if position + 1 < source.len {
            if source[position] == '/' && source[position + 1] == '*' { depth++; position += 2; continue; }
            if source[position] == '*' && source[position + 1] == '/' { depth--; position += 2; if depth == 0 { return; } continue; }
        }
        position++;
    }
    module_fail("GANDR-M005", "close the imported block comment with */ and close the function body", "unterminated block comment in imported Goose function", opening);
}
fn skip_goose_body() {
    take("{"); var depth: i64 = 1;
    while depth > 0 {
        let t = token(false);
        if t.kind == 0 && eq(t.value, "/") && position < source.len && source[position] == '*' { skip_imported_block_comment(t.pos); continue; }
        if t.kind == 0 && eq(t.value, "<eof>") { module_fail("GANDR-M005", "close the imported function body or remove the declaration", "unterminated imported Goose function", t.pos); }
        if t.kind == 1 && (eq(t.value, "embed_file") || eq(t.value, "embed_shader") || eq(t.value, "embed") || eq(t.value, "compile")) { module_fail("GANDR-M006", "move compile-time capabilities to a native-only module", "imported Goose compile-time capability is not allowed in shared GSX", t.pos); }
        if t.kind == 0 && eq(t.value, "{") { depth++; } else if t.kind == 0 && eq(t.value, "}") { depth--; }
    }
}
fn module_package_root(path: Text) -> Text {
    var root = path; var slash: i64 = -1;
    for c, j in view(path) { if c == '/' { slash = j; } }
    if slash >= 0 { root = store(view(path)[..slash]); }
    return root;
}
fn module_register_import(alias: Text, path: Text, owner: Text = Text {}, import_pos: i64 = -1) {
    let package_root = module_package_root(path);
    for imported in imported_modules {
        if same(imported.alias, alias) && !same(imported.path, package_root) { module_identity_fail(owner, import_pos, "GANDR-M020", "use one alias for each imported Goose package", "same Goose alias was used for different packages"); }
        if same(imported.path, package_root) {
            if !same(imported.alias, alias) { module_identity_fail(owner, import_pos, "GANDR-M020", "use one alias for each imported Goose package", "same Goose package was imported with different aliases"); }
            if imported.native_only { module_identity_fail(owner, import_pos, "GANDR-M022", "keep native resource adapters out of portable imports", "a native-only Goose package cannot also be imported as a portable package"); }
            return;
        }
    }
    imported_modules.push(ImportedModule { alias: alias, path: package_root });
}
fn module_register_native_import(alias: Text, path: Text, owner: Text = Text {}, import_pos: i64 = -1) {
    let package_root = module_package_root(path);
    for imported, index in imported_modules {
        if same(imported.path, package_root) {
            if !same(imported.alias, alias) { module_identity_fail(owner, import_pos, "GANDR-M020", "use one alias for each imported Goose package", "same Goose package was imported with different aliases"); }
            if !imported.native_only { module_identity_fail(owner, import_pos, "GANDR-M022", "keep native resource adapters out of portable imports", "a portable Goose package cannot also be used as a native-only resource adapter"); }
            return;
        }
        if same(imported.alias, alias) && !same(imported.path, package_root) { module_identity_fail(owner, import_pos, "GANDR-M020", "use one alias for each imported Goose package", "same Goose alias was used for different packages"); }
    }
    imported_modules.push(ImportedModule { alias: alias, path: package_root, native_only: true });
}
fn native_builtin_import(name: Text) -> bool {
    for builtin in ["std", "os", "json", "base64", "binary", "csv", "dictionary", "exception", "ffi", "mat", "math", "quat", "regex", "slice_pool", "slice_pool_internal", "slot_pool", "vec"] { if same(name, store(builtin)) { return true; } }
    return false;
}
fn module_ordinary_path(owner: Text, imported: Text, alias: Text, path_pos: i64) -> Text {
    let raw = view(imported);
    // Shared helper closures are deliberately project-local relative imports.
    // Package/registry resolution remains the direct-import contract.
    if raw.len < 2 || raw[0] != '.' || (raw[1] != '/' && (raw[1] != '.' || raw.len < 3 || raw[2] != '/')) {
        module_fail("GANDR-M018", "use a relative ./ or ../ helper import inside a shared package", "transitive Goose helper imports must be relative", path_pos);
    }
    let resolved = module_join(owner, imported);
    if file_exists(view(resolved)) { return resolved; }
    var direct: u8[>..] = []; direct.append(view(resolved)); direct.append(".goose");
    if file_exists(direct) { return store(direct); }
    var package: u8[>..] = []; package.append(view(resolved)); package.append("/"); package.append(view(alias)); package.append(".goose");
    if file_exists(package) { return store(package); }
    var message: u8[>..] = []; format(message, "cannot resolve transitive Goose helper import: ", view(imported)); module_fail("GANDR-M018", "point the relative path to an existing helper file or package containing the imported alias's .goose file", message, path_pos);
    return resolved;
}
fn imported_utf16_units(bytes: const u8[:]) -> i64 {
    var units: i64 = 0; var at: i64 = 0;
    while at < bytes.len {
        let c = bytes[at]; units += if c < 0x80 || c < 0xf0 { 1 } else { 2 };
        at += if c < 0x80 { 1 } else if c < 0xe0 { 2 } else if c < 0xf0 { 3 } else { 4 };
    }
    return units;
}
fn imported_source_position(offset: i64, line: i64&, character: i64&) {
    line = 0; var start: i64 = 0; var at: i64 = 0;
    while at < offset && at < source.len { if source[at] == '\n' { line++; start = at + 1; } at++; }
    character = imported_utf16_units(source[start..min(offset, source.len)]);
}
// Advance a saved source cursor to the next field. Imported records are small,
// but scanning each field from byte zero made metadata capture quadratic in a
// wide helper; this keeps the existing coordinate semantics in one linear walk.
fn imported_source_advance(offset: i64, cursor: i64&, line: i64&, character: i64&) {
    while cursor < offset && cursor < source.len {
        let c = source[cursor];
        if c == '\n' { line++; character = 0; cursor++; continue; }
        let width = if c < 0x80 { 1 } else if c < 0xe0 { 2 } else if c < 0xf0 { 3 } else { 4 };
        character += if width == 4 { 2 } else { 1 }; cursor += width;
    }
}
// Resource adapters are native-only, but their relative helper packages still
// have to be declared in the generated native model. Walk only import headers;
// never scan or execute adapter bodies as part of dependency discovery.
recursive fn scan_native_header(path: Text, alias: Text, owner: Text = Text {}, import_pos: i64 = -1) {
    if module_index(module_active, path) >= 0 { module_fail("GANDR-M019", "remove the relative helper cycle", "cyclic native adapter helper import", import_pos); }
    module_register_native_import(alias, path, owner, import_pos);
    if module_index(module_loaded, path) >= 0 { return; }
    module_active.push(path);
    let parent_source = store(source); let parent_filename = store(filename); let parent_position = position;
    load_source(view(path));
    while at("namespace") || at("import") {
        if at("namespace") { token(); take_name(); if eat("=") { take_name(); } take(";"); continue; }
        token(); let child_alias = take_name();
        if native_builtin_import(child_alias) { take(";"); continue; }
        if !eat("from") { module_fail("GANDR-M007", "use ordinary relative imports in native adapters", "native adapter imports require `import name from \"./helper\";`", peek().pos); }
        let imported_path = token(); if imported_path.kind != 3 { module_fail("GANDR-M018", "use a quoted relative helper path", "native adapter helper imports require a quoted relative path", imported_path.pos); }
        take(";"); let child = module_ordinary_path(path, imported_path.value, child_alias, imported_path.pos);
        scan_native_header(child, child_alias, path, imported_path.pos);
    }
    var raw: u8[>..] = []; if !read_file(view(path), raw) { fail("cannot read native resource adapter"); }
    module_loaded.push(path); module_hashes.push(store(sha256::hex(raw)));
    source.clear(); source.append(view(parent_source)); filename.clear(); filename.append(view(parent_filename)); position = parent_position;
    module_active.resize(module_active.len - 1);
}
recursive fn scan_goose_module(path: Text, alias: Text, owner: Text = Text {}, import_pos: i64 = -1) {
    if module_index(module_active, path) >= 0 { module_fail("GANDR-M019", "remove the relative helper cycle", "cyclic transitive Goose helper import", import_pos); }
    module_register_import(alias, path, owner, import_pos);
    if module_index(module_loaded, path) >= 0 { return; }
    module_active.push(path);
    let parent_source = store(source); let parent_filename = store(filename); let parent_position = position;
    load_source(view(path));
    var module_ns = Text {}; var module_pos: i64 = 0; let previous_alias = imported_module_alias; imported_module_alias = alias;
    // Register the package before walking children so a child in the same
    // package cannot add a second generated import with its own alias.
    while !at("<eof>") {
        let keyword = token();
        if eq(keyword.value, "namespace") {
            module_pos = peek().pos;
            if module_ns.len > 0 { module_fail("GANDR-M016", "declare the helper namespace once, matching its import alias", "imported Goose namespace is declared more than once", module_pos); }
            module_ns = take_name(); take(";"); continue;
        }
        if eq(keyword.value, "import") {
            let imported_pos = peek().pos; let imported = take_name();
            if same(imported, store("std")) { take(";"); continue; }
            if !eat("from") { module_fail("GANDR-M007", "import only std or a relative helper from a shared Goose module", "transitive Goose imports must use `import name from \"./helper\";`", imported_pos); }
            let imported_path = token(); if imported_path.kind != 3 { module_fail("GANDR-M018", "use a quoted relative helper path", "transitive Goose helper imports require a quoted relative path", imported_path.pos); }
            take(";");
            let child = module_ordinary_path(path, imported_path.value, imported, imported_path.pos);
            let saved_position = position;
            scan_goose_module(child, imported, path, imported_path.pos);
            load_source(view(path)); position = saved_position; imported_module_alias = alias;
            continue;
        }
        if eq(keyword.value, "enum") {
            let name_pos = peek().pos; let name = take_name(); let qualified = cat(alias, store("::"), name);
            if imported_enum_type(qualified) >= 0 || imported_record_type(qualified) >= 0 { module_fail("GANDR-M012", "declare the qualified enum or record name once, or rename this declaration", "duplicate imported type declaration", name_pos); }
            let typ = (ENUM_BASE + imported_enums.len) as i32; let body_start = position; var enum_decl_line: i64 = -1; var enum_decl_character: i64 = -1; imported_source_position(name_pos, enum_decl_line, enum_decl_character); var enum_line = enum_decl_line; var enum_character = enum_decl_character; var enum_cursor = name_pos; take("{"); var members = List {}; var value: i64 = 0;
            while !eat("}") { let member_pos = peek().pos; let member = take_name(); imported_source_advance(member_pos, enum_cursor, enum_line, enum_character); imported_members.push(ImportedEnumMember { name: cat(alias, store("::"), name, store("."), member), typ: typ, value: value, origin_file: path, origin_line: enum_line, origin_character: enum_character, origin_name_units: imported_utf16_units(view(member)) }); append(members, imported_members.len - 1); value++; if eat(",") { continue; } }
            validate_imported_enum_members(members, qualified, body_start);
            imported_enums.push(ImportedEnum { name: qualified, typ: typ, members: members, origin_file: path, origin_line: enum_decl_line, origin_character: enum_decl_character, origin_name_units: imported_utf16_units(view(name)) }); imported_enum_names.push(qualified); imported_enum_short_names.push(name); eat(";"); continue;
        }
        if eq(keyword.value, "struct") {
            let name_pos = peek().pos; let name = take_name(); var imported_line: i64 = -1; var imported_character: i64 = -1; imported_source_position(name_pos, imported_line, imported_character); let qualified = cat(alias, store("::"), name);
            if imported_enum_type(qualified) >= 0 || imported_record_type(qualified) >= 0 { module_fail("GANDR-M012", "declare the qualified enum or record name once, or rename this declaration", "duplicate imported type declaration", name_pos); }
            let local = cat(alias, store("__"), name); take("{"); var fields = List {}; var text_caps: i32[8] = [0; 8]; let field_base = imported_record_field_origins.len; var field_cursor = name_pos; var field_scan_line = imported_line; var field_scan_character = imported_character; var field_index: i64 = 0;
            while !eat("}") { let field_pos = peek().pos; imported_source_advance(field_pos, field_cursor, field_scan_line, field_scan_character); let field = take_name(); imported_record_field_origins.push(ImportedRecordFieldOrigin { line: field_scan_line, character: field_scan_character }); var prior = fields.head; while prior >= 0 { if same(nodes[edges[prior].value].text, field) { module_fail("GANDR-M008", "give each imported record field a unique name", "duplicate imported record field", field_pos); } prior = edges[prior].next; } take(":"); let field_type_pos = peek().pos; let field_type = take_name(); let nested = imported_record_type(cat(alias, store("::"), field_type)); let imported_enum = imported_enum_type(cat(alias, store("::"), field_type)); var typ = if same(field_type, store("i64")) { INT_TYPE } else if same(field_type, store("bool")) { BOOL_TYPE } else if nested >= 0 { nested } else if imported_enum >= 0 { imported_enum } else { -1 }; var cap: i32 = 0;
                if same(field_type, store("u8")) {
                    take("[");
                    if !eat(".") || !eat(".") { module_fail("GANDR-M009", "use u8[..N] with a literal N from 1 through 256 for result text fields", "imported text fields must use a bounded u8[..N] array", field_type_pos); }
                    let cap_token = token(); let parsed, ok = parse_int(view(cap_token.value)); if cap_token.kind != 2 || !ok || parsed < 1 || parsed > 256 { module_fail("GANDR-M009", "use u8[..N] with a literal N from 1 through 256 for result text fields", "imported text field capacity must be a literal from 1 through 256", field_type_pos); }
                    take("]"); typ = STRING_TYPE; cap = parsed as i32;
                }
                if typ < 0 { module_fail("GANDR-M009", "use i64, bool, a fieldless enum, a previously declared record, or bounded u8[..N] text fields", "imported records support only i64, bool, fieldless enums, previously declared records, and bounded u8[..N] text fields", field_type_pos); }
                if imported_enum >= 0 && (actions_mode || collection_mode) { module_fail("GANDR-M026", "keep imported enum record fields in private async-view, standalone async or the default synchronous profile", "imported enum record fields are unsupported in actions and collections", field_type_pos); }
                if nested >= 0 && (actions_mode || collection_mode) { module_fail("GANDR-M026", "flatten the imported record for this profile", "nested imported record arguments are unsupported in actions and collections", field_type_pos); }
                if field_index >= 8 { module_fail("GANDR-M011", "keep imported records at or below eight fields", "imported records support at most eight fields", name_pos); }
                text_caps[field_index] = cap; field_index++; append(fields, nodes.len); nodes.push(Node { kind: NAME, text: field, a: typ }); if eat(",") { continue; } }
            if fields.count == 0 { module_fail("GANDR-M010", "add at least one i64, bool, fieldless enum, or bounded text field", "imported records must have at least one field", name_pos); }
            if fields.count > 8 { module_fail("GANDR-M011", "keep imported records at or below eight fields", "imported records support at most eight fields", name_pos); }
            let local_index = records.len; let local = cat(store("ImportedRecord_"), number(local_index)); if record_index(local) >= 0 { module_fail("GANDR-M012", "rename the imported record or authored record", "imported record generated name collides with an authored record", name_pos); } records.push(RecordType { name: local, fields: fields }); let registered_type = RECORD_BASE + local_index as i32; if imported_record_has_nested(registered_type) { record_leaf_count(registered_type); if async_mode || async_view_mode { async_record_leaf_count(registered_type); } } imported_records.push(ImportedRecord { name: qualified, foreign: qualified, typ: registered_type, text_caps: text_caps, field_base: field_base, field_count: field_index, origin_file: path, origin_line: imported_line, origin_character: imported_character, origin_name_units: imported_utf16_units(view(name)) }); eat(";"); continue;
        }
        if eq(keyword.value, "extern") { module_fail("GANDR-M013", "move extern/native declarations to a native-only module", "imported Goose extern/native declarations are not supported in shared GSX", keyword.pos); }
        if eq(keyword.value, "fn") {
            let name_pos = peek().pos; let name = take_name(); var imported_line: i64 = -1; var imported_character: i64 = -1;
            imported_source_position(name_pos, imported_line, imported_character);
            let imported_parameter_base = imported_parameter_types.len;
            let imported = ImportedFunction { name: name, module: alias, origin_file: path, origin_line: imported_line, origin_character: imported_character, origin_name_units: imported_utf16_units(view(name)), parameter_base: imported_parameter_base }; take("(");
            imported.arity = parse_imported_parameters();
            take("->"); imported.result = imported_type(true); if imported.result >= RECORD_BASE && imported.result < LIST_BASE { for item in imported_records { if item.typ == imported.result { imported.foreign_result = item.foreign; } } } imported.adapter = cat(store("gsx_import_"), number(imported_functions.len)); skip_goose_body(); imported_functions.push(imported); continue;
        }
        module_fail("GANDR-M015", "export only namespace, std imports, enum, struct and fn declarations", "unsupported top-level declaration in imported Goose module", keyword.pos);
    }
    if module_ns.len == 0 || !same(module_ns, alias) { module_fail("GANDR-M016", "make the helper namespace exactly match its import alias", "imported Goose namespace must match its import alias", module_pos); }
    var sidecar: u8[>..] = []; sidecar.append(view(path)); var slash: i64 = -1; for c, j in view(path) { if c == '/' { slash = j; } }
    if slash >= 0 { sidecar.clear(); sidecar.append(view(path)[..slash + 1]); sidecar.append(view(alias)); sidecar.append(".build"); if file_exists(sidecar) { module_fail("GANDR-M017", "remove the native .build sidecar or keep this helper native-only", "imported Goose native build sidecars are not allowed in shared GSX", module_pos); } }
    let digest = raw_source_hash; module_loaded.push(path); module_hashes.push(digest);
    source.clear(); source.append(view(parent_source)); filename.clear(); filename.append(view(parent_filename)); position = parent_position; imported_module_alias = previous_alias;
    module_active.resize(module_active.len - 1);
}
fn imported_function_index(name: Text) -> i64 { for f, i in imported_functions { if same(cat(f.module, store("::"), f.name), name) { return i; } } return -1; }
fn imported_member_index(name: Text) -> i64 { for m, i in imported_members { if same(m.name, name) { return i; } } return -1; }
fn absolute_module_path(path: Text) -> Text {
    if path.len > 0 && view(path)[0] == '/' { return path; }
    var root: u8[>..] = [];
    if !env("GANDR_PROJECT_ROOT", root) {
        fail("relative GSX module paths require GANDR_PROJECT_ROOT; use an absolute source/output root for standalone compiler invocations");
    }
    if root.len == 0 || root[0] != '/' { fail("GANDR_PROJECT_ROOT must be an absolute path"); }
    return cat(store(root), store("/"), path);
}
fn imported_enum_zero(typ: i32) -> Text { for m in imported_members { if m.typ == typ { return m.name; } } return store("0"); }
fn imported_enum_valid(typ: i32, expression: Text) -> Text {
    var out: u8[>..] = ['(']; var first = true;
    for m in imported_members {
        if m.typ == typ {
            if !first { out.append(" || "); }
            first = false;
            format(out, "(", view(expression), " == ", view(m.name), ")");
        }
    }
    if first { out.append("false"); } out.append(")");
    return store(out);
}
fn imported_enum_ordinal_valid(typ: i32, expression: Text) -> Text {
    let index = typ - ENUM_BASE;
    if index < 0 || index >= imported_enums.len { return store("false"); }
    var out: u8[>..] = ['(']; var first = true; var edge = imported_enums[index].members.head;
    while edge >= 0 {
        let member = imported_members[edges[edge].value];
        if !first { out.append(" || "); } first = false;
        format(out, "(", view(expression), " == ", member.value, ")"); edge = edges[edge].next;
    }
    if first { out.append("false"); } out.append(")"); return store(out);
}

fn module_import_path(path: Text) -> Text {
    if module_emit_root.len == 0 { return path; }
    let root = view(absolute_module_path(module_emit_root)); let target = view(absolute_module_path(path)); var common: i64 = 0;
    while common < root.len && common < target.len && root[common] == target[common] { common++; }
    while common > 0 && root[common - 1] != '/' { common--; }
    var out: u8[>..] = []; var ups: i64 = 0; for c in root[common..] { if c == '/' { ups++; } }
    if root.len > common && root[root.len - 1] != '/' { ups++; }
    for i in ups { out.append("../"); }
    var start = common; if start < target.len && target[start] == '/' { start++; }
    out.append(target[start..]); return store(out);
}
recursive fn module_load(path: Text, owner: Text = Text {}, import_pos: i64 = -1, server_view: bool = false) {
    if module_index(module_active, path) >= 0 {
        if owner.len > 0 && import_pos >= 0 {
            module_identity_fail(owner, import_pos, "GANDR-M019", "remove the GSX import that closes the cycle, or move shared components into an acyclic dependency", "cyclic GSX module import");
        }
        fail("cyclic GSX module import", import_pos);
    }
    if module_index(module_loaded, path) >= 0 { return; }
    if !file_exists(view(path)) && module_index(module_overlays, path) < 0 {
        var message: u8[>..] = []; format(message, "cannot resolve GSX module import: ", view(path));
        if owner.len > 0 && import_pos >= 0 {
            module_import_path_fail(owner, import_pos, message, "point the dotted import to an existing project-local GSX file; import .shared.card resolves to shared/card.gsx");
        }
        fail(message, import_pos);
    }
    module_active.push(path);
    load_source(view(path));
    parse_file = store(filename); parse_source = store(source);
    let import_start = module_imports.len;
    // Import declarations are required before declarations. Discover and
    // resolve them first so imported record types are available when the
    // dependent component's parameter annotations are parsed.
    while at("import") { token(); parse_import_declaration(); }
    let declaration_position = position;
    collect_resource_aliases(path, declaration_position);
    load_source(view(path)); position = declaration_position;
    let has_imports = module_imports.len > import_start;
    var cursor = import_start;
    while cursor < module_imports.len {
        let edge = module_imports[cursor];
        if same(edge.owner, path) {
            if server_view && owner.len > 0 && edge.ordinary {
                module_identity_fail(edge.owner, edge.path_pos, "", "declare Goose helper imports in --functions or --server-functions, then import the view component with a dotted GSX path", "imported server-function view components cannot declare Goose imports");
            }
            var resolved = if edge.ordinary { module_import_join(edge) } else { module_join(path, edge.path) };
            if edge.ordinary {
                var package_path: u8[>..] = []; package_path.append(view(resolved));
                if !file_exists(view(resolved)) {
                    var direct: u8[>..] = []; direct.append(view(resolved)); direct.append(".goose");
                    if file_exists(direct) { resolved = store(direct); }
                    else { package_path.append("/"); package_path.append(view(edge.alias)); package_path.append(".goose"); resolved = store(package_path); }
                }
                if !file_exists(view(resolved)) && module_index(module_overlays, resolved) < 0 {
                    var message: u8[>..] = []; format(message, "cannot resolve Goose module import: ", view(edge.path));
                    module_import_path_fail(edge.owner, edge.path_pos, message, "point the import to an existing Goose helper file or a package containing the imported alias's .goose file");
                }
                if resource_alias_for(path, edge.alias) {
                    scan_native_header(resolved, edge.alias, edge.owner, edge.path_pos);
                } else { scan_goose_module(resolved, edge.alias, edge.owner, edge.path_pos); }
            } else { module_load(resolved, edge.owner, edge.path_pos, server_view); }
        }
        cursor++;
    }
    // Recursive imports can replace the shared source/position arenas. A file
    // without imports still has its original source, raw hash and context.
    if has_imports { load_source(view(path)); }
    position = declaration_position;
    parse();
    if colocated_css_mode {
        module_signature.append("module:");
        append_render_source(module_signature, filename, source, true);
        module_signature.push('\n');
    } else { format(module_signature, "module:", source.len, ":", source, "\n"); }
    module_loaded.push(path);
    module_hashes.push(raw_source_hash);
    module_active.resize(module_active.len - 1);
}
