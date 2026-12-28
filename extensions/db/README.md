# Gandr database package — B162 proof

This package is a deliberately small typed-database proof, not a finished ORM.
The canonical schema is [schema.db](schema.db), consumed by the Goose-written
[generate.goose](generate.goose) generator. The generator parses the declared
table, columns, types, modifiers and projection, then emits the typed API and
SQL metadata into `build/packages/db`; no checked-in generated API is used. The
SQLite adapter receives generated schema/insert/select SQL at runtime rather
than containing a second table definition. The API exposes distinct column
types, an equality predicate for the integer primary key, a parameterized
SQLite read and insert, and a named projection that omits `active`. SQLite rows
are copied into Goose-owned storage before the call returns.

Current scope: native/server only; one canonical schema input; generated typed
record/column API and SQL metadata; SQLite in-memory execution; prepared
statements; compile-time rejection of invalid columns, values, and omitted
projection fields; and synchronous execution. The B025 first slice
adds `extensions/db/async`: a two-slot libuv admission queue copies arguments and
results, serializes one SQLite connection under a mutex, and drains before
close. It uses canonical B003 `async_tasks` tickets and stores, so off-owner
completion is delivered only through the owner-side service pump. Cancellation
changes delivery to a cancelled task; it does not roll back a write already
running, and this package makes no exactly-once claim.

The async wrapper now also exposes bounded `update` and `delete` task
operations. They use operation kinds 3 and 4 in the same two-slot serialized
worker and deliver `Updated`, `Deleted`, `Missing`, or `Failed` through the
owner pump. Cancellation and close behavior are unchanged.

B304 adds the bounded generated mutation slice: a schema-specific update value
(`UsersUpdate` for the canonical schema), prepared `UPDATE` and `DELETE`
statements keyed by the typed primary-key predicate, and `MutationResult` with
changed/missing/failed outcomes. It remains native/server-only and does not
make the ToDo sample persistent. See
[database-mutations.md](../../docs/design/database-mutations.md) and
`tests/fixtures/database-mutations`.

Run `python3 extensions/db/check.py` for the focused proof, or
`python3 extensions/db/build.py` to populate `build/packages/db` with generated
sources and build the smoke executable. The check also generates and executes
`schema-variation.db` (`members`, `member_id`, `label`, `enabled`) to prove the
generator consumes input rather than matching a users fixture.

Run `python3 extensions/db/check_mutations.py` for the isolated B304 update/delete
proof and its compile-time wrong-update-type rejection.

The generator currently accepts exactly one table with an i64 primary key,
a required text column (up to 127 bytes) and a required boolean column, plus
a named primary-key/text projection. It derives names and SQL from that input;
it is not an arbitrary schema compiler or a chainable query builder. The small
`.db` input format is provisional package tooling, not new Gandr language syntax.

The adapter uses checked, non-reused connection tokens and copies text by explicit
length. The original synchronous connection table is single-threaded. The worker
profile admits one active database and two jobs, with explicit service/close
ownership. General pools, richer errors and persisted storage remain open. No database library code is linked into browser Wasm.

Run `python3 extensions/db/check_async.py` for the authored B025 proof. It first
runs `build.py --generate-only`, then compiles `extensions/db/async/AsyncSQLite.goose`
with its adjacent native `.build` file. The host supplies SQLite/libuv headers
and libraries through `SQLITE_PREFIX`/`CONDA_PREFIX` or the project pixi
environment; no machine-specific path is embedded in the package.

The published async example shows the normal insert/read task flow. The separate
`async/Conformance.goose` checks admission, cancellation, repeated reads and
close/reopen without adding that verification machinery to the teaching source.

The shared-reactor profile attaches the same worker to the externally owned libuv
loop before database initialization. Its service method never pumps that loop.
`reactor/db_reactor.goose` tracks request-owned query delivery; `close_ready` lets
an external owner drain without using the blocking CLI helper. The actual
`examples/database_reads` component uses a generated server function during SSR
and browser refresh, with a native-only typed result encoder. The demo is public
and memory-only, not persistent storage or a permission policy. See
[the integration contract](../../docs/design/database-reactor.md).
