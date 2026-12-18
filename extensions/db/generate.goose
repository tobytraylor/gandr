import std;
import os;

struct Field { name: u8[64] = [0; 64], len: i64 = 0, kind: i32 = 0, primary: bool = false, required: bool = false }
struct Schema { table: u8[64] = [0; 64], table_len: i64 = 0, fields: Field[3] = [Field {}; 3], count: i64 = 0, projection: i32[2] = [-1; 2], projection_name: u8[64] = [0; 64], projection_len: i64 = 0 }

fn fail(message: const u8[:]) { write_stderr(message); write_stderr("\n"); exit(2); }
fn text(s: const u8[64]&, len: i64) -> const u8[:] { return s[..len]; }
fn identifier_char(c: u8, first: bool) -> bool { return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_' || (!first && c >= '0' && c <= '9'); }
fn copy_name(out: u8[64]&, out_len: i64&, value: const u8[:]) { if value.len == 0 || value.len >= 64 || !identifier_char(value[0], true) { fail("schema identifier is invalid"); } for c, i in value { if !identifier_char(c, i == 0) { fail("schema identifier is invalid"); } out[i] = c; } out_len = value.len; }
fn next_word(line: const u8[:], cursor: i64, out: u8[64]&, out_len: i64&) -> i64 {
    var i = cursor; while i < line.len && (line[i] == ' ' || line[i] == '\t' || line[i] == '\r') { i++; }
    let start = i; while i < line.len && line[i] != ' ' && line[i] != '\t' && line[i] != '\r' { i++; }
    out_len = 0; if i > start { out_len = i - start; if out_len >= 64 { fail("schema token is too long"); } for c, j in line[start..i] { out[j] = c; } }
    return i;
}
fn word(line: const u8[:], n: i64, out: u8[64]&, out_len: i64&) -> bool {
    var cursor: i64 = 0; var found: i64 = 0; var scratch: u8[64] = [0; 64]; var length: i64 = 0;
    while cursor < line.len { cursor = next_word(line, cursor, scratch, length); if length == 0 { break; } if found == n { out_len = length; for c, i in scratch[..length] { out[i] = c; } return true; } found++; }
    return false;
}
fn line(source: const u8[:], start: i64, out: u8[>..]&) -> i64 {
    var end = start; while end < source.len && source[end] != '\n' { end++; }
    out.clear(); out.append(source[start..end]); return if end < source.len { end + 1 } else { end };
}
fn same(a: const u8[:], b: const u8[:]) -> bool { return a == b; }
fn kind(value: const u8[:]) -> i32 { if same(value, "i64") { return 1; } if same(value, "text") { return 2; } if same(value, "bool") { return 3; } return 0; }
fn upper(c: u8) -> u8 { return if c >= 'a' && c <= 'z' { c - 32 } else { c }; }
fn type_name(out: u8[>..]&, name: const u8[:], suffix: const u8[:]) { if name.len == 0 { fail("empty schema name"); } var capitalize = true; for c in name { if c == '_' { capitalize = true; } else { out.push(if capitalize { upper(c) } else { c }); capitalize = false; } } out.append(suffix); }
fn parse(source: const u8[:]) -> Schema {
    var schema = Schema {}; var cursor: i64 = 0; var parsed_table = false;
    while cursor < source.len {
        var raw: u8[>..] = []; cursor = line(source, cursor, raw); var keyword: u8[64] = [0; 64]; var keyword_len: i64 = 0;
        if !word(raw, 0, keyword, keyword_len) { continue; }
        if same(keyword[..keyword_len], "table") {
            if parsed_table || !word(raw, 1, keyword, keyword_len) { fail("schema requires one table name"); }
            copy_name(schema.table, schema.table_len, keyword[..keyword_len]); parsed_table = true;
        } else if same(keyword[..keyword_len], "column") {
            if schema.count >= 3 || !word(raw, 1, keyword, keyword_len) { fail("schema requires at most three named columns"); }
            let index = schema.count; copy_name(schema.fields[index].name, schema.fields[index].len, keyword[..keyword_len]);
            if !word(raw, 2, keyword, keyword_len) { fail("column is missing its type"); }
            schema.fields[index].kind = kind(keyword[..keyword_len]); if schema.fields[index].kind == 0 { fail("unsupported column type"); }
            if word(raw, 3, keyword, keyword_len) { if same(keyword[..keyword_len], "primary") { schema.fields[index].primary = true; } else if same(keyword[..keyword_len], "required") { schema.fields[index].required = true; } else { fail("unsupported column modifier"); } }
            schema.count++;
        } else if same(keyword[..keyword_len], "projection") {
            if schema.projection_len != 0 || !word(raw, 1, keyword, keyword_len) { fail("schema requires one named projection"); }
            copy_name(schema.projection_name, schema.projection_len, keyword[..keyword_len]);
            var first: u8[64] = [0; 64]; var first_len: i64 = 0; var second: u8[64] = [0; 64]; var second_len: i64 = 0;
            if !word(raw, 2, first, first_len) || !word(raw, 3, second, second_len) { fail("projection requires two fields"); }
            schema.projection[0] = -1; schema.projection[1] = -1;
            for i in schema.count { if same(schema.fields[i].name[..schema.fields[i].len], first[..first_len]) { schema.projection[0] = i as i32; } if same(schema.fields[i].name[..schema.fields[i].len], second[..second_len]) { schema.projection[1] = i as i32; } }
        } else { fail("unsupported schema declaration"); }
    }
    if !parsed_table || schema.count != 3 || schema.projection[0] < 0 || schema.projection[1] < 0 { fail("schema needs one table, three columns, and a valid two-field projection"); }
    var primary = 0; for i in schema.count { if schema.fields[i].primary { primary++; } }
    if primary != 1 || !schema.fields[0].primary || schema.fields[0].kind != 1 { fail("first column must be the single i64 primary key"); }
    if schema.fields[1].kind != 2 || schema.fields[2].kind != 3 || !schema.fields[1].required || !schema.fields[2].required { fail("bounded proof requires required text then bool columns"); }
    if schema.projection_len == 0 || schema.projection[0] != 0 || schema.projection[1] != 1 { fail("bounded proof requires a named primary-key/text projection"); }
    return schema;
}
fn emit_api(s: const Schema&, out: u8[>..]&) {
    let table = text(s.table, s.table_len); let id = text(s.fields[0].name, s.fields[0].len); let name = text(s.fields[1].name, s.fields[1].len); let active = text(s.fields[2].name, s.fields[2].len);
    var table_type: u8[>..] = []; type_name(table_type, table, "Table"); var row_type: u8[>..] = []; type_name(row_type, table, "Row"); var update_type: u8[>..] = []; type_name(update_type, table, "Update"); var projection_type: u8[>..] = []; type_name(projection_type, text(s.projection_name, s.projection_len), "");
    var id_col:     u8[>..] = []; type_name(id_col, id, "Column");
    format(out, "namespace db;\nimport std;\n\nenum MutationStatus { Failed, Changed, Missing }\nstruct MutationResult { status: MutationStatus = MutationStatus.Failed }\nstruct ", row_type, " { ", id, ": i64 = 0, ", name, "_len: i64 = 0, ", name, ": u8[128] = [0; 128], ", active, ": bool = false }\nstruct ", projection_type, " { ", id, ": i64 = 0, ", name, "_len: i64 = 0, ", name, ": u8[128] = [0; 128] }\nstruct ", update_type, " { ", name, "_len: i64 = 0, ", name, ": u8[128] = [0; 128], ", active, ": bool = false }\n");
    format(out, "struct Database { handle: i64 = 0 }\nstruct ", id_col, " {}\nstruct NameColumn {}\nstruct ActiveColumn {}\nstruct ", table_type, " { ", id, ": ", id_col, " = ", id_col, " {}, ", name, ": NameColumn = NameColumn {}, ", active, ": ActiveColumn = ActiveColumn {} }\nstruct IdEquals { value: i64 = 0 }\n\n");
    out.append("extern fn sqlite_open_memory() -> i64;\nextern fn sqlite_close(handle: i64);\nextern fn sqlite_exec_schema(handle: i64, schema: const u8[:]) -> bool;\n");
    out.append("extern fn sqlite_insert_row(handle: i64, sql: const u8[:], name: const u8[:], active: bool, id: i64&) -> bool;\nextern fn sqlite_select_row(handle: i64, sql: const u8[:], id: i64, out_id: i64&, name: u8[128]&, name_len: i64&, active: bool&) -> bool;\nextern fn sqlite_update_row(handle: i64, sql: const u8[:], id: i64, name: const u8[:], active: bool) -> i32;\nextern fn sqlite_delete_row(handle: i64, sql: const u8[:], id: i64) -> i32;\n\n");
    format(out, "const SCHEMA: const u8[:] = \"CREATE TABLE ", table, " (", id, " INTEGER PRIMARY KEY, ", name, " TEXT NOT NULL, ", active, " INTEGER NOT NULL);\";\nconst INSERT_SQL: const u8[:] = \"INSERT INTO ", table, "(", name, ",", active, ") VALUES (?1,?2)\";\nconst SELECT_SQL: const u8[:] = \"SELECT ", id, ",", name, ",", active, " FROM ", table, " WHERE ", id, " = ?1\";\n");
    format(out, "const PROJECT_SQL: const u8[:] = \"SELECT ", id, ",", name, " FROM ", table, " WHERE ", id, " = ?1\";\nconst UPDATE_SQL: const u8[:] = \"UPDATE ", table, " SET ", name, " = ?1, ", active, " = ?2 WHERE ", id, " = ?3\";\nconst DELETE_SQL: const u8[:] = \"DELETE FROM ", table, " WHERE ", id, " = ?1\";\n");
    format(out, "fn open() -> Database { var database = Database { handle: sqlite_open_memory() }; if database.handle != 0 { if !sqlite_exec_schema(database.handle, SCHEMA) { sqlite_close(database.handle); database.handle = 0; } } return database; }\nfn close(database: Database&) { if database.handle != 0 { sqlite_close(database.handle); database.handle = 0; } }\nfn ", table, "() -> ", table_type, " { return ", table_type, " {}; }\nfn eq(column: const ", id_col, "&, value: i64) -> IdEquals { return IdEquals { value: value }; }\n");
    format(out, "fn insert_user(database: Database&, user: ", row_type, "&) -> bool { return database.handle != 0 && sqlite_insert_row(database.handle, INSERT_SQL, user.", name, "[..user.", name, "_len], user.", active, ", user.", id, "); }\nfn select_by_id(database: Database&, predicate: IdEquals, user: ", row_type, "&) -> bool { return database.handle != 0 && sqlite_select_row(database.handle, SELECT_SQL, predicate.value, user.", id, ", user.", name, ", user.", name, "_len, user.", active, "); }\nfn select_id_name(database: Database&, predicate: IdEquals, user: ", projection_type, "&) -> bool { var active = false; return database.handle != 0 && sqlite_select_row(database.handle, PROJECT_SQL, predicate.value, user.", id, ", user.", name, ", user.", name, "_len, active); }\nfn update_user(database: Database&, predicate: IdEquals, update: ", update_type, ") -> MutationResult { if database.handle == 0 || update.", name, "_len < 0 || update.", name, "_len > 127 { return MutationResult {}; } let result = sqlite_update_row(database.handle, UPDATE_SQL, predicate.value, update.", name, "[..update.", name, "_len], update.", active, "); return MutationResult { status: if result == 1 { MutationStatus.Changed } else if result == 2 { MutationStatus.Missing } else { MutationStatus.Failed } }; }\nfn delete_user(database: Database&, predicate: IdEquals) -> MutationResult { if database.handle == 0 { return MutationResult {}; } let result = sqlite_delete_row(database.handle, DELETE_SQL, predicate.value); return MutationResult { status: if result == 1 { MutationStatus.Changed } else if result == 2 { MutationStatus.Missing } else { MutationStatus.Failed } }; }\n");
}
fn emit_sql(s: const Schema&, out: u8[>..]&) { let table = text(s.table, s.table_len); let id = text(s.fields[0].name, s.fields[0].len); let name = text(s.fields[1].name, s.fields[1].len); let active = text(s.fields[2].name, s.fields[2].len); format(out, "CREATE TABLE ", table, " (", id, " INTEGER PRIMARY KEY, ", name, " TEXT NOT NULL, ", active, " INTEGER NOT NULL);\n"); }
fn main() { let argv = args(); if argv.len != 4 { fail("usage: db-generate SCHEMA API_OUT SQL_OUT"); } var source: u8[>..] = []; if !read_file(argv[1], source) { fail("cannot read schema"); } let schema = parse(source); var api: u8[>..] = []; emit_api(schema, api); if !write_file_atomic(argv[2], api) { fail("cannot write generated API"); } var sql: u8[>..] = []; emit_sql(schema, sql); if !write_file_atomic(argv[3], sql) { fail("cannot write generated SQL"); } }
