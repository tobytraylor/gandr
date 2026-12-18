#include <stdint.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>
#include <sqlite3.h>

typedef struct { unsigned char *data; int64_t len; } db_slice_u8;

/* Single-threaded native proof: handles are checked tokens, never raw pointers. */
typedef struct { int64_t token; sqlite3 *value; } db_slot;
static db_slot databases[32];
static int64_t next_token = 1;
static sqlite3 *lookup(int64_t handle) {
  for (size_t i = 0; i < 32; ++i)
    if (databases[i].token == handle && handle > 0) return databases[i].value;
  return NULL;
}

int64_t sqlite_open_memory(void) {
  sqlite3 *db = NULL;
  if (sqlite3_open(":memory:", &db) != SQLITE_OK) { if (db) sqlite3_close(db); return 0; }
  if (next_token < INT64_MAX) {
    for (size_t i = 0; i < 32; ++i) if (!databases[i].value) {
      databases[i].value = db; databases[i].token = next_token++;
      return databases[i].token;
    }
  }
  sqlite3_close(db); return 0;
}
void sqlite_close(int64_t handle) {
  for (size_t i = 0; i < 32; ++i) if (databases[i].token == handle && handle > 0) {
    sqlite3_close(databases[i].value);
    databases[i].value = NULL; databases[i].token = 0; return;
  }
}
int sqlite_exec_schema(int64_t handle, db_slice_u8 schema) {
  sqlite3 *db = lookup(handle); sqlite3_stmt *stmt = NULL;
  if (!db || !schema.data || schema.len < 1 || schema.len > INT32_MAX) return 0;
  if (sqlite3_prepare_v2(db, (const char *)schema.data, (int)schema.len, &stmt, NULL) != SQLITE_OK) return 0;
  int ok = stmt && sqlite3_step(stmt) == SQLITE_DONE;
  sqlite3_finalize(stmt);
  return ok;
}

int sqlite_insert_row(int64_t handle, db_slice_u8 sql, db_slice_u8 name, unsigned char active, int64_t *id) {
  sqlite3 *db = lookup(handle); sqlite3_stmt *stmt = NULL;
  if (!db || !id || !sql.data || sql.len < 1 || sql.len > INT32_MAX || !name.data || name.len < 0 || name.len > 127) return 0;
  if (sqlite3_prepare_v2(db, (const char *)sql.data, (int)sql.len, &stmt, NULL) != SQLITE_OK) return 0;
  int ok = sqlite3_bind_text(stmt, 1, (const char *)name.data, (int)name.len, SQLITE_TRANSIENT) == SQLITE_OK;
  ok = ok && sqlite3_bind_int(stmt, 2, active ? 1 : 0) == SQLITE_OK;
  ok = ok && sqlite3_step(stmt) == SQLITE_DONE;
  if (ok) *id = (int64_t)sqlite3_last_insert_rowid(db);
  sqlite3_finalize(stmt); return ok;
}

int sqlite_select_row(int64_t handle, db_slice_u8 sql, int64_t id, int64_t *out_id, unsigned char *name, int64_t *name_len, unsigned char *active) {
  sqlite3 *db = lookup(handle); sqlite3_stmt *stmt = NULL;
  if (!db || !sql.data || sql.len < 1 || sql.len > INT32_MAX || !out_id || !name || !name_len || !active) return 0;
  if (sqlite3_prepare_v2(db, (const char *)sql.data, (int)sql.len, &stmt, NULL) != SQLITE_OK) return 0;
  int ok = sqlite3_bind_int64(stmt, 1, id) == SQLITE_OK && sqlite3_step(stmt) == SQLITE_ROW;
  if (ok) {
    const unsigned char *text = sqlite3_column_text(stmt, 1); int length = sqlite3_column_bytes(stmt, 1);
    if (!text || length < 0 || length >= 128) ok = 0;
    else { *out_id = sqlite3_column_int64(stmt, 0); memcpy(name, text, (size_t)length); memset(name + length, 0, 128u - (size_t)length); *name_len = length; *active = sqlite3_column_count(stmt) > 2 && sqlite3_column_int(stmt, 2) != 0; }
  }
  sqlite3_finalize(stmt); return ok;
}

/* Mutation results: 0 is adapter error, 1 changed one row, 2 no matching row. */
int sqlite_update_row(int64_t handle, db_slice_u8 sql, int64_t id, db_slice_u8 name, unsigned char active) {
  sqlite3 *db = lookup(handle); sqlite3_stmt *stmt = NULL;
  if (!db || !sql.data || sql.len < 1 || sql.len > INT32_MAX || !name.data || name.len < 0 || name.len > 127) return 0;
  if (sqlite3_prepare_v2(db, (const char *)sql.data, (int)sql.len, &stmt, NULL) != SQLITE_OK) return 0;
  int ok = sqlite3_bind_text(stmt, 1, (const char *)name.data, (int)name.len, SQLITE_TRANSIENT) == SQLITE_OK;
  ok = ok && sqlite3_bind_int(stmt, 2, active ? 1 : 0) == SQLITE_OK;
  ok = ok && sqlite3_bind_int64(stmt, 3, id) == SQLITE_OK;
  ok = ok && sqlite3_step(stmt) == SQLITE_DONE;
  int result = ok ? (sqlite3_changes(db) == 0 ? 2 : 1) : 0;
  sqlite3_finalize(stmt); return result;
}

int sqlite_delete_row(int64_t handle, db_slice_u8 sql, int64_t id) {
  sqlite3 *db = lookup(handle); sqlite3_stmt *stmt = NULL;
  if (!db || !sql.data || sql.len < 1 || sql.len > INT32_MAX) return 0;
  if (sqlite3_prepare_v2(db, (const char *)sql.data, (int)sql.len, &stmt, NULL) != SQLITE_OK) return 0;
  int ok = sqlite3_bind_int64(stmt, 1, id) == SQLITE_OK && sqlite3_step(stmt) == SQLITE_DONE;
  int result = ok ? (sqlite3_changes(db) == 0 ? 2 : 1) : 0;
  sqlite3_finalize(stmt); return result;
}
