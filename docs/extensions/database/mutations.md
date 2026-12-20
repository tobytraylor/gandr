---
title: "Async database mutations / Extensions / Gandr"
description: "Typed, bounded SQLite update and delete tasks."
eyebrow: "OPTIONAL EXTENSION"
---

# Async database mutations

Update and delete rows without blocking the request owner.

This optional database package provides schema-generated synchronous mutations
and a bounded asynchronous worker path. It is generic database functionality,
not persistence for the ToDo sample.

## Async update and delete

The async API uses the same owned task and two-slot worker model as reads. In a
standalone native program, `finish` is a convenience that services the owner
loop until the task completes:

```goose
let changed = db_async::finish(database,
    db_async::update(database, user_id, "Grace", false));
let removed = db_async::finish(database,
    db_async::delete(database, user_id));
```

`finish` is not for an HTTP request handler. A server keeps the request loop
responsive by starting the task, returning to its shared loop, and later
calling the owner-side nonblocking `service`/`read` path when completion is
available. The worker owns SQLite execution; the request owner owns delivery
and shutdown.

Results distinguish `Updated`/`Deleted`, `Missing`, and `Failed`. A cancelled
task loses result-delivery authority; cancellation does not roll back a write
that has already started. The owner-side service pump remains responsible for
completion and shutdown.

The source-backed native example is
`extensions/db/async/MutationExample.goose`. Its code and terminal output
is generated from that file:

<!-- gandr:example {"ref":"DocDatabaseMutations"} -->
```goose
import std;
import db_async;
import db from "../../../build/packages/db";
import async_tasks from "../../../packages/runtime/tasks";
namespace q = async_tasks;

fn main() {
    var database = db_async::create();
    let inserted = db_async::finish(database, db_async::insert(database, "Ada", true));
    assert(inserted.status == q::SUCCEEDED && inserted.value.status == db_async::Status.Inserted);
    let changed = db_async::finish(database, db_async::update(database, inserted.value.id, "Grace", false));
    assert(changed.status == q::SUCCEEDED && changed.value.status == db_async::Status.Updated);
    let removed = db_async::finish(database, db_async::delete(database, inserted.value.id));
    assert(removed.status == q::SUCCEEDED && removed.value.status == db_async::Status.Deleted);
    let missing = db_async::finish(database, db_async::delete(database, inserted.value.id));
    assert(missing.status == q::SUCCEEDED && missing.value.status == db_async::Status.Missing);
    db_async::close(database);
    print("async mutation proof passed");
}
```
<!-- /gandr:example -->

**Output**
<!-- gandr:example {"ref":"DocDatabaseMutationsOutput"} -->
```text
async mutation proof passed
```
<!-- /gandr:example -->

Build it from the repository root after generating the selected schema package:

```sh
python3 extensions/db/build.py --out build/packages/db --generate-only
goose build --debug --standalone \
  -o build/database-mutation-example extensions/db/async/MutationExample.goose
build/database-mutation-example
```

The example prints [`async mutation proof passed`](../../reference/async.md). It uses an in-memory SQLite
connection and does not provide durable application storage, transactions,
migrations, pooling, or a general query builder.
