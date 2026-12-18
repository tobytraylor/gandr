# c-orm evaluation for Gandr

Research-only review: 2026-12-13. This is an evaluation of
[SamuelMarks/c-orm](https://github.com/SamuelMarks/c-orm), not an integration
or endorsement. The reviewed upstream revision is
[`58e289573548f7344dcf7a4471df87aa996702c6`](https://github.com/SamuelMarks/c-orm/commit/58e289573548f7344dcf7a4471df87aa996702c6).
The source archive and hashes are recorded in
[`build/research/c-orm/manifest.json`](../../build/research/c-orm/manifest.json).
No Gandr compiler, runtime, server, dependency graph, or backlog item was
changed. No benchmark or package installation was performed.

## Recommendation

**Worker recommendation: evaluate further; do not select c-orm as the initial database layer yet.**
This is a recommendation from source inspection, not a project adoption/rejection decision.
It has a useful C ABI shape and broad CRUD features, but its advertised async
API is a callback wrapper around synchronous driver calls. It becomes deferred
only when the caller supplies an external executor. The repository does not
provide a worker pool or event-loop driver, and its `THREAD_POOL` modality
without an executor runs the operation while holding a per-connection mutex.
That is not the nonblocking, independently-owned database work required by
Gandr's production reactor.

The strongest near-term option remains a small typed Goose adapter over a
selected native driver: SQLite first for local/native development, then a
separate PostgreSQL adapter using libpq's send/consume/result APIs. c-orm can
remain a useful reference or later optional native adapter if it demonstrates
real executor integration and stable ownership contracts.

## What is implemented versus advertised

| Area | Source-backed finding | Status for Gandr |
|---|---|---|
| Async callbacks | `c_orm_*_async` builds a job and calls the synchronous `c_orm_insert`, `find_all`, `update`, `delete`, or raw execution functions. With no external executor it invokes the job and callback inline. | Implemented wrapper; not nonblocking I/O |
| External dispatch | A caller-provided `submit(task_fn, task_ctx, user_data)` can run the job elsewhere. The test executor invokes it immediately, not on a worker. | Extension point only |
| Worker pool | README and roadmap describe worker-thread dispatch as planned. No pool implementation is supplied by this revision. | Advertised/planned, not implemented here |
| Event-loop I/O | The executor callback can be an application event loop, but c-orm does not translate driver operations into readiness steps. | Caller responsibility |
| Cancellation | No cancellation handle, cancel callback, driver interrupt, or cancellation state is exposed by the async job API. | Missing |
| SQLite/PostgreSQL/MySQL | Driver source exists for all three, with prepared binding and result hydration. | Source implemented; this review did not run it |
| Migrations | Versioned UP/DOWN SQL loading, checksums, dry-run/options, locks, and transaction calls exist. | Source implemented; migration policy still needs Gandr design |
| Tests | The repository has async API coverage and a real in-memory SQLite callback test. It does not test delayed concurrent jobs, cancellation, or a real worker pool. | Basic callback behavior tested |

Evidence: [async implementation](https://github.com/SamuelMarks/c-orm/blob/58e289573548f7344dcf7a4471df87aa996702c6/src/c_orm_async.c#L112-L262), [inline fallback contract](https://github.com/SamuelMarks/c-orm/blob/58e289573548f7344dcf7a4471df87aa996702c6/include/c_orm_api.h#L988-L1001), [async test executor](https://github.com/SamuelMarks/c-orm/blob/58e289573548f7344dcf7a4471df87aa996702c6/tests/e2e/test_db_stubs.c#L426-L438), and [async tests](https://github.com/SamuelMarks/c-orm/blob/58e289573548f7344dcf7a4471df87aa996702c6/tests/e2e/test_db_stubs.c#L531-L717).

## Async and blocking behavior

The job descriptor stores raw pointers to the database, metadata, input/output
objects, SQL, callback, and context. An externally submitted job is copied to
heap storage and reference-counted until the executor callback returns. This
does not copy the input object, output object, metadata, SQL, or callback
context; callers must keep all of them valid until completion. There is no
owner cancellation or stale-result suppression.

`c_orm_async_exec_op` immediately calls the synchronous CRUD functions. SQLite
eventually calls `sqlite3_step`; PostgreSQL calls blocking `PQexecPrepared`;
MySQL calls blocking `mysql_stmt_execute`. These calls may be safely moved to a
worker supplied by Gandr, but they must not run on the reactor thread. The
PostgreSQL driver does not load `PQsendQuery`, `PQconsumeInput`, `PQisBusy`, or
`PQgetResult`, so it cannot currently participate in readiness-driven libpq
I/O. The README's “worker-thread dispatch planned” warning is accurate.

The `C_ORM_MODALITY_THREAD_POOL` path is not a worker pool: when selected with
no executor context it creates a mutex and executes the synchronous job under
that mutex. Pool acquisition also waits by unlocking, sleeping in millisecond
slices, and retrying. Those are acceptable bounded native helpers but are not
reactor operations. Relevant source: [dispatch](https://github.com/SamuelMarks/c-orm/blob/58e289573548f7344dcf7a4471df87aa996702c6/src/c_orm_async.c#L203-L263), [driver calls](https://github.com/SamuelMarks/c-orm/blob/58e289573548f7344dcf7a4471df87aa996702c6/src/c_orm_postgres.c#L1105-L1118), [SQLite stepping](https://github.com/SamuelMarks/c-orm/blob/58e289573548f7344dcf7a4471df87aa996702c6/src/c_orm_sqlite.c#L822-L900), [MySQL execution](https://github.com/SamuelMarks/c-orm/blob/58e289573548f7344dcf7a4471df87aa996702c6/src/c_orm_mysql.c#L1313-L1346), and [pool wait](https://github.com/SamuelMarks/c-orm/blob/58e289573548f7344dcf7a4471df87aa996702c6/src/c_orm_pool.c#L289-L332).

## C ABI and Goose binding feasibility

Binding the narrow core is feasible. Database and statement handles are opaque
pointers; operations return one `c_orm_error_t` and write results through
explicit out-pointers. The driver vtable already separates prepare, scalar
binding, blob binding, NULL binding, step, column reads, reset, and finalize.
That is straightforward to expose as a Goose-native server-only adapter with
explicit `owned` result rows.

The ownership boundary needs care:

* Input structs are borrowed/read-only for insert/update; c-orm does not take
  ownership.
* Hydrated strings and nullable primitive pointers are heap allocated and must
  be released with generated `*_free` helpers. Arrays require a corresponding
  `*_Array_free`.
* SQLite text/blob column pointers are borrowed from the live statement and
  become invalid after reset/finalize/next-row operations; Gandr must copy them
  into its owned row representation before publication.
* PostgreSQL result strings/blobs are borrowed from `PGresult` and require the
  result to remain alive; `PQclear` must occur only after copying.
* The library supports replaceable malloc/realloc/free hooks, but that does not
  provide arena ownership or automatic cancellation. Goose should not expose
  arbitrary c-orm pointers across a signal/component boundary.

The scalar, text, blob, and NULL vtable operations are present, and hydration
copies dynamic fields. This is workable for a generated adapter, but it is a
larger ownership surface than a small direct driver binding. See the [vtable](https://github.com/SamuelMarks/c-orm/blob/58e289573548f7344dcf7a4471df87aa996702c6/include/c_orm_db.h#L87-L174)
and [memory rules](https://github.com/SamuelMarks/c-orm/blob/58e289573548f7344dcf7a4471df87aa996702c6/docs/MEMORY.md#L7-L20).

## SQL, transactions, and migrations

The normal generated CRUD path uses prepared statements and typed bind
functions, including strings, blobs, decimals, and NULL. The query/AST builders
render dialect placeholders (`?` or PostgreSQL `$N`). This is materially safer
than interpolating user values. Raw SQL APIs still exist, so a Gandr adapter
must keep raw SQL explicitly marked and never treat it as parameterized.

Transactions are exposed as begin/commit/rollback. For most drivers the current
implementation emits raw `BEGIN`, `COMMIT`, and `ROLLBACK`; ODBC/Db2 use native
transaction calls. This is usable but leaves transaction ownership, connection
pinning, cancellation, and nested/savepoint policy for Gandr. Migrations load
files, track version/name/hash, offer UP/DOWN, dry-run and hooks, and use
transactions/locks. The migration format is a useful workflow reference, not a
reason to make c-orm a required runtime dependency.

Evidence: [prepared vtable and bind API](https://github.com/SamuelMarks/c-orm/blob/58e289573548f7344dcf7a4471df87aa996702c6/include/c_orm_db.h#L115-L174), [transaction implementation](https://github.com/SamuelMarks/c-orm/blob/58e289573548f7344dcf7a4471df87aa996702c6/src/c_orm_api.c#L6349-L6415), and [migration API](https://github.com/SamuelMarks/c-orm/blob/58e289573548f7344dcf7a4471df87aa996702c6/include/c_orm_migrations.h#L19-L182).

## Backends and portability

The CMake configuration can link or dynamically load SQLite, PostgreSQL, and
MySQL/MariaDB; ODBC and Db2 are additional optional backends. Emscripten forces
SQLite linked and PostgreSQL/MySQL off, and adds an IDBFS link option. This
means the browser/Wasm profile is an embedded SQLite/virtual-filesystem build,
not a browser-safe network database client. A Gandr server-function call must
keep all database access server-only and return a serialized typed result to
browser Wasm.

The project builds a large c-orm target containing drivers, code generation,
copybook support, OAuth helpers, migrations, and multiple dependencies. It also
uses CMake `FetchContent` Git `master` fallbacks for cdd-c, c-fs,
c89stringutils, c-str-span, Parson and test tooling. That is a reproducibility
and license-audit concern for a Gandr distribution. The repository offers both
Apache-2.0 and MIT license files; the transitive dependency licenses and pinned
revisions would need their own manifest before vendoring.

Evidence: [Emscripten/backend switches](https://github.com/SamuelMarks/c-orm/blob/58e289573548f7344dcf7a4471df87aa996702c6/CMakeLists.txt#L159-L176), [target composition](https://github.com/SamuelMarks/c-orm/blob/58e289573548f7344dcf7a4471df87aa996702c6/CMakeLists.txt#L752-L827), [dependency fetches](https://github.com/SamuelMarks/c-orm/blob/58e289573548f7344dcf7a4471df87aa996702c6/CMakeLists.txt#L639-L715), and [license statement](https://github.com/SamuelMarks/c-orm/blob/58e289573548f7344dcf7a4471df87aa996702c6/README.md#L140-L153).

## Comparison with a direct typed adapter

| Choice | Advantage | Cost/risk |
|---|---|---|
| c-orm | Broad drivers, generated C records, query builder, migrations, pooling, prepared binds | Large dependency surface; blocking async façade; raw pointers and manual cleanup; no cancellation/readiness driver |
| Direct SQLite + typed Goose adapter | Small, controllable ABI; easy local/native smoke; explicit copy-to-owned rows and worker boundary | We must define schema mapping, migrations, row decoding and pool policy |
| Direct libpq + typed Goose adapter | Can use PostgreSQL's actual nonblocking send/consume/result protocol and integrate with Gandr's reactor | More driver-specific code; connection/result state machine and cancellation need careful design |

For Gandr's goals, direct adapters are the better first proof. The c-orm
vtable can inform the shape, but wrapping the full library would import its
blocking and ownership decisions before Gandr has accepted them.

## Small first experiment if evaluation continues

Qualitative effort: **small-to-medium** for SQLite; **medium** for PostgreSQL.
Keep it outside the production API until it passes these checks:

1. A native-only Goose binding for SQLite with one generated row type, one
   parameterized insert/select, scalar/text/blob/NULL decoding, and explicit
   owned row cleanup.
2. Run that operation through Gandr's existing blocking-work offload boundary,
   proving the reactor thread never calls `sqlite3_step`.
3. Add cancellation/supersession at the Goose task layer, not by pretending
   c-orm's callback API cancels work.
4. Separately prototype one libpq operation using `PQsendQueryParams`, socket
   readiness, `PQconsumeInput`, and `PQgetResult`; compare its state machine with
   the SQLite worker adapter.
5. Only then decide whether a narrow c-orm adapter is useful. Do not expose
   c-orm's raw `c_orm_db_t`, statement handles, or borrowed driver pointers to
   application Goose code.

## Prioritized risks

1. **High:** “async” does not mean nonblocking; PostgreSQL/SQLite/MySQL calls
   block unless an external executor moves them off the reactor.
2. **High:** no cancellation or stale-result ownership contract; input/output
   pointers can outlive the caller unless Gandr wraps and copies them.
3. **High:** PostgreSQL implementation uses `PQexecPrepared`, so it cannot use
   the readiness-driven server architecture without a new driver path.
4. **Medium:** Emscripten support is SQLite/IDBFS-specific and should not be
   mistaken for a general Gandr server-Wasm database solution.
5. **Medium:** broad CMake dependency graph and floating Git `master` fetches
   complicate reproducible builds, license review, and small Wasm delivery.
6. **Medium:** transaction and pool handles need explicit owner/connection
   affinity in a fan-out runtime; c-orm does not supply that Gandr contract.
7. **Low:** project tests cover callback/error branches and in-memory SQLite,
   but not delayed concurrent execution, actual thread-pool overlap, driver
   cancellation, or load behavior. No performance claim is made here.

## Integration decision still open

Blocking calls alone do not rule out c-orm: Gandr deliberately has a bounded
worker boundary for blocking drivers. A useful c-orm-specific next experiment
would bind one SQLite model and parameterized operation, run it on those workers,
copy the completed row into owned Goose storage, and prove cleanup after owner
cancellation. That would test the value of reusing its ORM/migration machinery
rather than assuming we should recreate it. A direct libpq adapter is a separate
comparison, not a prerequisite or an adopted replacement.

All database access would remain server-only. A native database dependency does
not by itself enlarge browser Wasm; backend build/deployment size, server-Wasm
host support and browser delivery size must be assessed separately. No runtime,
performance, security or production-maturity guarantee follows from this review.
