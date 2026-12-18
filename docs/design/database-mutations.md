# Generated database mutations

Gandr's database package now has a bounded mutation slice (B304, under B025/B162).
The existing Goose schema generator emits parameterized `UPDATE` and `DELETE`
operations keyed by the schema's typed integer primary-key predicate:

```goose
var patch = db::UsersUpdate { active: false };
let changed = db::update_user(database, db::eq(table.id, user_id), patch);
let removed = db::delete_user(database, db::eq(table.id, user_id));
```

`UsersUpdate` is generated from the schema, so callers cannot pass a row or an
unrelated column type. `MutationResult.status` is `Changed`, `Missing`, or
`Failed`; a missing key is not confused with an adapter failure. Values are
bound through prepared statements, and the adapter copies only bounded UTF-8
text into SQLite. The current proof supports the existing three-column schema
shape (i64 primary key, required text, required bool), one in-memory SQLite
connection, and native execution. Generated field names follow the schema
(the variation proof uses `MembersUpdate.label` and `enabled`).

This is not persistent ToDo storage, a connection pool, transactions,
migrations, rich errors, or a general query builder. Those remain separate
work. The asynchronous wrapper now exposes `update` and `delete` task
operations through the same bounded two-slot serialized worker. Results
distinguish `Updated`/`Deleted`, `Missing`, and `Failed`. Cancellation retains
the existing contract: it removes result-delivery authority but does not roll
back a write that has already started.

Run the focused proof with the normal SQLite development environment:

```sh
python3 packages/db/build.py --out build/six-worker/db/generated --generate-only
GOOSE_HOME=$(mktemp -d) goose build --debug --standalone \
  -o build/six-worker/db/mutation/app examples/database_mutations/Mutations.goose
build/six-worker/db/mutation/app
```

The source-backed example is `examples/database_mutations/Mutations.goose`.
