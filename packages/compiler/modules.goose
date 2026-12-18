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
fn imported_record_has_text(typ: i32) -> bool {
    for item in imported_records {
        if item.typ != typ { continue; }
        for cap in item.text_caps { if cap > 0 { return true; } }
    }
    return false;
}
fn imported_type(result: bool = false) -> i32 {
    let type_pos = peek().pos; let first = take_name();
    if same(first, store("const")) { if result { module_fail("GANDR-M001", "return owned bounded text as u8[>..]", "imported Goose results cannot be const slices", type_pos); } let next = take_name(); if !same(next, store("u8")) { module_fail("GANDR-M002", "declare text parameters as const u8[:]", "imported Goose const parameters must be const u8 slices", type_pos); } take("["); take(":"); take("]"); return STRING_TYPE; }
    if same(first, store("i64")) { return INT_TYPE; }
    if same(first, store("bool")) { return BOOL_TYPE; }
    if same(first, store("u8")) { if !result { module_fail("GANDR-M002", "declare text parameters as const u8[:]", "imported text parameters must be const u8[:]", type_pos); } take("["); take(">"); take("."); take("."); take("]"); return STRING_TYPE; }
    let enum_type = imported_enum_type(cat(imported_module_alias, store("::"), first)); if enum_type >= 0 { return enum_type; }
    let qualified = cat(imported_module_alias, store("::"), first); let record_type = imported_record_type(qualified); if record_type >= 0 { return record_type; }
    var message: u8[>..] = []; format(message, "unsupported imported Goose type: ", view(first)); hint_code("GANDR-M004", "use i64, bool, a fieldless enum, bounded text, or a supported flat record argument/result"); fail(message, type_pos); return INT_TYPE;
}
fn skip_goose_body() {
    take("{"); var depth: i64 = 1;
    while depth > 0 { let t = token(); if eq(t.value, "<eof>") { module_fail("GANDR-M005", "close the imported function body or remove the declaration", "unterminated imported Goose function", t.pos); } if eq(t.value, "embed_file") || eq(t.value, "embed_shader") || eq(t.value, "embed") || eq(t.value, "compile") { module_fail("GANDR-M006", "move compile-time capabilities to a native-only module", "imported Goose compile-time capability is not allowed in shared GSX", t.pos); } if eq(t.value, "{") { depth++; } else if eq(t.value, "}") { depth--; } }
}
fn module_package_root(path: Text) -> Text {
    var root = path; var slash: i64 = -1;
    for c, j in view(path) { if c == '/' { slash = j; } }
    if slash >= 0 { root = store(view(path)[..slash]); }
    return root;
}
fn module_register_import(alias: Text, path: Text) {
    let package_root = module_package_root(path);
    for imported in imported_modules {
        if same(imported.alias, alias) && !same(imported.path, package_root) { module_fail("GANDR-M020", "use one alias for each imported Goose package", "same Goose alias was used for different packages", -1); }
        if same(imported.path, package_root) {
            if !same(imported.alias, alias) { module_fail("GANDR-M020", "use one alias for each imported Goose package", "same Goose package was imported with different aliases", -1); }
            return;
        }
    }
    imported_modules.push(ImportedModule { alias: alias, path: package_root });
}
fn module_ordinary_path(owner: Text, imported: Text, alias: Text) -> Text {
    let raw = view(imported);
    // Shared helper closures are deliberately project-local relative imports.
    // Package/registry resolution remains the direct-import contract.
    if raw.len < 2 || raw[0] != '.' || (raw[1] != '/' && (raw[1] != '.' || raw.len < 3 || raw[2] != '/')) {
        module_fail("GANDR-M018", "use a relative ./ or ../ helper import inside a shared package", "transitive Goose helper imports must be relative", -1);
    }
    let resolved = module_join(owner, imported);
    if file_exists(view(resolved)) { return resolved; }
    var direct: u8[>..] = []; direct.append(view(resolved)); direct.append(".goose");
    if file_exists(direct) { return store(direct); }
    var package: u8[>..] = []; package.append(view(resolved)); package.append("/"); package.append(view(alias)); package.append(".goose");
    if file_exists(package) { return store(package); }
    var message: u8[>..] = []; format(message, "cannot resolve transitive Goose helper import: ", view(imported)); fail(message);
    return resolved;
}
recursive fn scan_goose_module(path: Text, alias: Text) {
    if module_index(module_active, path) >= 0 { module_fail("GANDR-M019", "remove the relative helper cycle", "cyclic transitive Goose helper import", -1); }
    if module_index(module_loaded, path) >= 0 { return; }
    module_active.push(path);
    let parent_source = store(source); let parent_filename = store(filename); let parent_position = position;
    load_source(view(path));
    var module_ns = Text {}; var module_pos: i64 = parent_position; let previous_alias = imported_module_alias; imported_module_alias = alias;
    // Register the package before walking children so a child in the same
    // package cannot add a second generated import with its own alias.
    module_register_import(alias, path);
    while !at("<eof>") {
        let keyword = token();
        if eq(keyword.value, "namespace") { module_pos = peek().pos; module_ns = take_name(); take(";"); continue; }
        if eq(keyword.value, "import") {
            let imported_pos = peek().pos; let imported = take_name();
            if same(imported, store("std")) { take(";"); continue; }
            if !eat("from") { module_fail("GANDR-M007", "import only std or a relative helper from a shared Goose module", "transitive Goose imports must use `import name from \"./helper\";`", imported_pos); }
            let imported_path = token(); if imported_path.kind != 3 { module_fail("GANDR-M018", "use a quoted relative helper path", "transitive Goose helper imports require a quoted relative path", imported_path.pos); }
            take(";");
            let child = module_ordinary_path(path, imported_path.value, imported);
            let saved_position = position;
            scan_goose_module(child, imported);
            load_source(view(path)); position = saved_position; imported_module_alias = alias;
            continue;
        }
        if eq(keyword.value, "enum") {
            let name_pos = peek().pos; let name = take_name(); let typ = (ENUM_BASE + imported_enums.len) as i32; take("{"); var members = List {}; var value: i64 = 0;
            while !eat("}") { let member = take_name(); imported_members.push(ImportedEnumMember { name: cat(alias, store("::"), name, store("."), member), typ: typ, value: value }); append(members, imported_members.len - 1); value++; if eat(",") { continue; } }
            imported_enums.push(ImportedEnum { name: cat(alias, store("::"), name), typ: typ, members: members }); imported_enum_names.push(cat(alias, store("::"), name)); imported_enum_short_names.push(name); eat(";"); continue;
        }
        if eq(keyword.value, "struct") {
            let name_pos = peek().pos; let name = take_name(); let qualified = cat(alias, store("::"), name); let local = cat(alias, store("__"), name); take("{"); var fields = List {}; var text_caps: i32[8] = [0; 8]; var field_index: i64 = 0;
            while !eat("}") { let field_pos = peek().pos; let field = take_name(); var prior = fields.head; while prior >= 0 { if same(nodes[edges[prior].value].text, field) { module_fail("GANDR-M008", "give each imported record field a unique name", "duplicate imported record field", field_pos); } prior = edges[prior].next; } take(":"); let field_type_pos = peek().pos; let field_type = take_name(); var typ = if same(field_type, store("i64")) { INT_TYPE } else if same(field_type, store("bool")) { BOOL_TYPE } else { -1 }; var cap: i32 = 0;
                if same(field_type, store("u8")) {
                    take("[");
                    if !eat(".") || !eat(".") { module_fail("GANDR-M009", "use u8[..N] with a literal N from 1 through 256 for result text fields", "imported text fields must use a bounded u8[..N] array", field_type_pos); }
                    let cap_token = token(); let parsed, ok = parse_int(view(cap_token.value)); if cap_token.kind != 2 || !ok || parsed < 1 || parsed > 256 { module_fail("GANDR-M009", "use u8[..N] with a literal N from 1 through 256 for result text fields", "imported text field capacity must be a literal from 1 through 256", field_type_pos); }
                    take("]"); typ = STRING_TYPE; cap = parsed as i32;
                }
                if typ < 0 { module_fail("GANDR-M009", "use i64, bool, or bounded u8[..N] text fields", "imported records support only i64, bool, and bounded u8[..N] text fields", field_type_pos); }
                if field_index >= 8 { module_fail("GANDR-M011", "keep imported records at or below eight fields", "imported records support at most eight fields", name_pos); }
                text_caps[field_index] = cap; field_index++; append(fields, nodes.len); nodes.push(Node { kind: NAME, text: field, a: typ }); if eat(",") { continue; } }
            if fields.count == 0 { module_fail("GANDR-M010", "add at least one i64, bool, or bounded text field", "imported records must have at least one field", name_pos); }
            if fields.count > 8 { module_fail("GANDR-M011", "keep imported records at or below eight fields", "imported records support at most eight fields", name_pos); }
            let local_index = records.len; let local = cat(store("ImportedRecord_"), number(local_index)); if record_index(local) >= 0 { module_fail("GANDR-M012", "rename the imported record or authored record", "imported record generated name collides with an authored record", name_pos); } records.push(RecordType { name: local, fields: fields }); imported_records.push(ImportedRecord { name: qualified, foreign: qualified, typ: RECORD_BASE + local_index as i32, text_caps: text_caps }); eat(";"); continue;
        }
        if eq(keyword.value, "extern") { module_fail("GANDR-M013", "move extern/native declarations to a native-only module", "imported Goose extern/native declarations are not supported in shared GSX", keyword.pos); }
        if eq(keyword.value, "fn") {
            let name_pos = peek().pos; let name = take_name(); take("("); var imported = ImportedFunction { name: name, module: alias };
            if !eat(")") { loop { take_name(); take(":"); if imported.arity >= 4 { module_fail("GANDR-M014", "keep imported helper functions at or below four parameters", "imported Goose functions support at most four parameters", name_pos); } imported.params[imported.arity] = imported_type(); imported.arity++; if eat(")") { break; } take(","); } }
            take("->"); imported.result = imported_type(true); if imported.result >= RECORD_BASE && imported.result < LIST_BASE { for item in imported_records { if item.typ == imported.result { imported.foreign_result = item.foreign; } } } for i in imported.arity { if imported.params[i] >= RECORD_BASE && imported.params[i] < LIST_BASE && imported_record_has_text(imported.params[i]) { module_fail("GANDR-M021", "use i64/bool-only record parameters or pass text separately as const u8[:]", "imported functions cannot accept text-bearing record parameters", name_pos); } } imported.adapter = cat(store("gsx_import_"), number(imported_functions.len)); skip_goose_body(); imported_functions.push(imported); continue;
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
    var out: u8[>..] = []; var first = true;
    for m in imported_members {
        if m.typ == typ {
            if !first { out.append(" || "); }
            first = false;
            format(out, "(", view(expression), " == ", view(m.name), ")");
        }
    }
    if first { out.append("false"); }
    return store(out);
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
recursive fn module_load(path: Text) {
    if module_index(module_active, path) >= 0 { fail("cyclic GSX module import"); }
    if module_index(module_loaded, path) >= 0 { return; }
    if !file_exists(view(path)) && module_index(module_overlays, path) < 0 { var message: u8[>..] = []; format(message, "cannot resolve GSX module import: ", view(path)); fail(message); }
    module_active.push(path);
    load_source(view(path));
    parse_file = store(filename); parse_source = store(source);
    let import_start = module_imports.len;
    // Import declarations are required before declarations. Discover and
    // resolve them first so imported record types are available when the
    // dependent component's parameter annotations are parsed.
    while at("import") { token(); parse_import_declaration(); }
    let declaration_position = position;
    let has_imports = module_imports.len > import_start;
    var cursor = import_start;
    while cursor < module_imports.len {
        let edge = module_imports[cursor];
        if same(edge.owner, path) {
            var resolved = module_join(path, edge.path);
            if edge.ordinary {
                var package_path: u8[>..] = []; package_path.append(view(resolved));
                if !file_exists(view(resolved)) {
                    var direct: u8[>..] = []; direct.append(view(resolved)); direct.append(".goose");
                    if file_exists(direct) { resolved = store(direct); }
                    else { package_path.append("/"); package_path.append(view(edge.alias)); package_path.append(".goose"); resolved = store(package_path); }
                }
                if module_index(module_loaded, resolved) < 0 { scan_goose_module(resolved, edge.alias); }
            } else { module_load(resolved); }
        }
        cursor++;
    }
    // Recursive imports can replace the shared source/position arenas. A file
    // without imports still has its original source, raw hash and context.
    if has_imports { load_source(view(path)); }
    position = declaration_position;
    parse();
    format(module_signature, "module:", source.len, ":", source, "\n");
    module_loaded.push(path);
    module_hashes.push(raw_source_hash);
    module_active.resize(module_active.len - 1);
}
