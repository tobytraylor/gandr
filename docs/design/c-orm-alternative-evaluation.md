# Alternative C ORM evaluation: Gom 2.x

Research-only review: 2026-12-13. This is the second candidate review after
the pinned [c-orm evaluation](c-orm-evaluation.md). The selected candidate for
deeper review is [GNOME Gom](https://gitlab.gnome.org/GNOME/gom), inspected at
current-main commit
[`697515ef3e5a3ab6d4f9592182929aceb893d29e`](https://gitlab.gnome.org/GNOME/gom/-/commit/697515ef3e5a3ab6d4f9592182929aceb893d29e).
The archive, metadata, and source hashes are in
[`build/research/gom/manifest.json`](../../build/research/gom/manifest.json).
No Gandr compiler/runtime/server/source plan was changed; no package was
installed, built, benchmarked, or integrated.

## Important version boundary

This review is of the new `libgom-2` ABI on `main`, version `2.0.alpha`—not
the old packaged/wiki Gom 0.5.x. The old material describes a SQLite-only
library. Current Gom advertises and implements both SQLite and PostgreSQL
drivers, Dex futures, sessions, identity mapping, relationships, and
migrations. The current README explicitly labels the API alpha and says some
features remain in progress. See the [current API overview](https://gnome.pages.gitlab.gnome.org/gom/libgom-2/overview.html)
and the author's [new-ABI announcement](https://blogs.gnome.org/chergert/2026/06/09/a-data-layer-for-gtk-applications/).

## Candidate screening

* **Gom 2.x — selected for deeper review.** It is a real C ABI with a useful
  ORM surface, prepared parameter paths, typed records, entity/session
  identity maps, relationship metadata, schema migration, SQLite pooling,
  PostgreSQL support, and a future-based async design.
* **sqxclib — rejected as the primary candidate.** Its C99 schema/type and
  migration machinery is useful, but its query path interpolates SQL strings,
  has no async/pool/cancellation API, and has no allocator boundary. It is a
  reasonable schema-only comparison; see its pinned source archive under
  `build/research/sqxclib/`.
* **c-orm — already reviewed.** It has a small C ABI and prepared-bind vtable,
  but its async API wraps synchronous drivers and delegates execution to an
  external executor; see [the first report](c-orm-evaluation.md).
* **csorma — rejected.** It is SQLite/SQLCipher-only, uses a Java generator,
  has a GPL-3.0 license, and its README lists important ORM limitations. It
  would require an explicit distribution/license decision as well as accepting
  those technical constraints; it is not the selected candidate.
* **Hoel — rejected.** Its upstream identifies it as unmaintained.
  libdbi/libpq/libsqlite3 are driver/connection baselines, not ORMs. C++ ORM
  libraries would need a C ABI shim around their C++ implementation and are not strict-C candidates.

## Recommendation

**Evaluate Gom further, but do not adopt it yet.** Among the candidates it is
the strongest reusable foundation for a native server database layer: its
current source contains actual async composition, a SQLite per-lease worker,
SQLite pooling, PostgreSQL futures, prepared parameter binding, transactions,
typed values, identity maps, and migration code. It still has material risks:
the API is alpha, the dependency surface is GLib/GObject/libdex, the object
and `GValue` model is not a natural Goose representation, and the license is
LGPL-2.1-or-later rather than the project's Apache-2.0 license. It should be
backend-only and must not be pulled into browser Wasm artifacts.

The direct-driver baseline remains important: a small typed SQLite adapter is
a smaller first query experiment, while direct libpq gives us explicit
control over PostgreSQL readiness. Neither provides a replacement ORM: matching
Gom's mapping, schema and migration features would be additional implementation. Gom is
worth a focused proof because it may save substantial work in schema,
mapping, transactions, and migrations without requiring us to write a whole
ORM.

## Advertised, implemented, tested

| Area | Advertised | Source status in pinned main | Repository tests |
|---|---|---|---|
| Mapping | GObject entities/records, metadata, identity and relationships | Implemented in public/private C headers and entity/session code | Many SQLite, PostgreSQL, entity, relation and migration tests exist; not run |
| Query/mutation | Builders, cursor iteration, CRUD, count, ordering and expressions | Implemented; SQLite and PostgreSQL drivers create prepared statements/parameter arrays | Tests exist; not run |
| Values/ownership | GValue scalar/string/date/bytes and nullable values | Implemented; rows copy into GValues, bytes use GBytes, strings are duplicated by record APIs | Not tested here |
| Transactions | Session commit/rollback and mutation transactions | Implemented through driver sessions | Tests exist; not run |
| Migrations | Registry/schema introspection, automatic and custom migrations | Implemented; custom migration callbacks return DexFuture | Tests exist; not run |
| Async | DexFuture API and fibers | Implemented. SQLite runs each lease serially on a dedicated worker; PostgreSQL composes pgsql-glib futures and Dex fibers | Not run |
| Pooling | SQLite leases; PostgreSQL pool through pgsql-glib | Implemented in current source | Not run |
| Cancellation | Future disposal/close paths and driver cleanup | No clear public per-query cancellation token or database interrupt contract found | Not established |
| Wasm | No browser/Wasm promise in reviewed docs/build | Not established; GLib/GObject/libdex and native DB clients make browser use unsuitable | Not tested |

## C ABI, mapping, and ownership

Gom exposes ordinary C headers and GObject-derived types, so a generated Goose
binding is technically feasible. The cost is not just function signatures:
the useful model is `GObject` + `GValue` + `GBytes` + `GListModel`, with
reference-counted objects and `DexFuture *` results. A Goose adapter would
need explicit retain/release wrappers and conversion rules rather than passing
Goose linear values directly.

The record API distinguishes borrowed access from duplication. For example,
`gom_record_dup_column_string()` returns a newly allocated string, and
`gom_record_dup_column_bytes()` returns a referenced `GBytes`; the SQLite
cursor converts integer, float, text, blob and NULL columns to `GValue` values.
This is safer than a raw driver callback, but it still requires a clear
Goose-owned copy boundary and a policy for `G_TYPE_POINTER` NULL values.

Evidence: [record ownership APIs](https://gitlab.gnome.org/GNOME/gom/-/blob/697515ef3e5a3ab6d4f9592182929aceb893d29e/lib/gom-record.c#L350-417),
[SQLite row conversion](https://gitlab.gnome.org/GNOME/gom/-/blob/697515ef3e5a3ab6d4f9592182929aceb893d29e/lib/sqlite/gom-sqlite-cursor.c#L90-143),
and [entity metadata/relations](https://gitlab.gnome.org/GNOME/gom/-/blob/697515ef3e5a3ab6d4f9592182929aceb893d29e/lib/gom-entity.h#L104-228).

## Query safety, transactions, and migrations

Unlike sqxclib, the reviewed Gom drivers retain a prepared/bound path. SQLite
uses `sqlite3_prepare_v2()` and `sqlite3_bind_*()` for generated query values;
PostgreSQL builds placeholder SQL and a typed parameter array before invoking
the pgsql-glib query runner. This is a meaningful security advantage, though
raw/custom SQL APIs still need a Gandr policy.

Sessions expose query, mutation, persist, flush, commit and rollback futures.
Entity sessions track pending/dirty entities and identity keys. The registry
and migrators inspect relation metadata and apply schema changes. These are
valuable reusable features, but migration policy, deploy locking, and schema
compatibility still need a Gandr-level contract.

Evidence: [SQLite prepared binding](https://gitlab.gnome.org/GNOME/gom/-/blob/697515ef3e5a3ab6d4f9592182929aceb893d29e/lib/sqlite/gom-sqlite-driver.c#L2395-2530),
[PostgreSQL placeholder/params](https://gitlab.gnome.org/GNOME/gom/-/blob/697515ef3e5a3ab6d4f9592182929aceb893d29e/lib/pgsql/gom-pgsql-driver.c#L1800-1900),
and [session transaction interface](https://gitlab.gnome.org/GNOME/gom/-/blob/697515ef3e5a3ab6d4f9592182929aceb893d29e/lib/gom-session-private.h#L50-120).

## Async, blocking, pooling, and cancellation

Gom's async behavior is real, but the two backends differ:

* SQLite's native calls are blocking and are isolated per lease on a dedicated
  worker thread. `gom_sqlite_lease_state_invoke()` queues a job in an async
  queue, retains the lease and request, then resolves a Dex promise. The
  connection pool bounds leases and connection opening. This fits Gandr's
  bounded blocking-worker design, but it is not nonblocking SQLite I/O and
  each lease serializes work.
* PostgreSQL uses `pgsql-glib` futures for connection/query/transaction
  operations, then runs Dex fibers to compose count queries, cursors,
  mutations, and commits. That is closer to the desired event-loop model,
  but it adds the pgsql-glib dependency and its executor/connection policy.

No public per-operation cancellation token or database interrupt path was
found in the inspected Gom API. Closing a cursor/session cleans up resources,
and disposing futures prevents delivery, but a running SQLite call cannot be
assumed interruptible. Gandr would still need owner tokens, stale-result
suppression, and guaranteed cleanup around every FFI request.

Evidence: [SQLite lease worker](https://gitlab.gnome.org/GNOME/gom/-/blob/697515ef3e5a3ab6d4f9592182929aceb893d29e/lib/sqlite/gom-sqlite-lease.c#L362-431),
[SQLite query dispatch](https://gitlab.gnome.org/GNOME/gom/-/blob/697515ef3e5a3ab6d4f9592182929aceb893d29e/lib/sqlite/gom-sqlite-driver.c#L362-450),
[PostgreSQL async composition](https://gitlab.gnome.org/GNOME/gom/-/blob/697515ef3e5a3ab6d4f9592182929aceb893d29e/lib/pgsql/gom-pgsql-driver.c#L1925-2005).

## Build, license, portability, and Wasm

The current build requires Meson, GLib/GIO/GObject 2.84+, GModule, libm, and
libdex 1.2+. SQLite uses the sqlite3mc subproject; PostgreSQL is optional via
`pgsql-glib-1`; introspection/Vala are optional. The project is
LGPL-2.1-or-later. These dependencies are substantial compared with a direct
SQLite/libpq adapter and must be kept server-only. No Emscripten/WASI profile,
browser database host, or Wasm build claim was found.

Evidence: [top-level build requirements](https://gitlab.gnome.org/GNOME/gom/-/blob/697515ef3e5a3ab6d4f9592182929aceb893d29e/meson.build#L1-54),
[library dependencies and backend selection](https://gitlab.gnome.org/GNOME/gom/-/blob/697515ef3e5a3ab6d4f9592182929aceb893d29e/lib/meson.build#L102-179),
and [license](https://gitlab.gnome.org/GNOME/gom/-/blob/697515ef3e5a3ab6d4f9592182929aceb893d29e/COPYING).

## Comparison and small first proof

| Choice | Reusable value | Main gap |
|---|---|---|
| Gom 2.x | Prepared queries, typed records, identity/session model, relationships, migrations, SQLite pool, PostgreSQL futures | Alpha ABI; GLib/GObject/libdex and LGPL; no Goose allocator/ownership model; cancellation contract unclear |
| pinned c-orm | Small C ABI and prepared-binding vtable | Synchronous drivers need our executor, ownership/cancellation bridge and reproducible dependency packaging |
| sqxclib | C schema/type/migration machinery | Interpolated SQL, blocking drivers, no pool/cancel |
| Direct typed drivers | Smallest runtime and explicit Gandr ownership | Gandr must author mapping, query, migration and pool policy |

Small proof proposal, qualitative **medium-to-high effort**:

1. Keep Gom server-only and bind only the stable-looking `GomRepository`,
   `GomQuery`, `GomCursor`, `GomRecord`, and `DexFuture` surface.
2. Create one generated `User` entity and SQLite schema. Execute one prepared
   read and one insert/update through the existing Gandr async task boundary.
3. Convert rows into Goose-owned values before publishing; test owner
   cancellation, stale replies, cursor close, transaction rollback, and all
   GObject/Dex references.
4. Verify whether the generated binding can hide GLib/GValue without making
   ordinary Gandr code carry GObject conventions. Only after that, repeat the
   proof with PostgreSQL and inspect actual concurrent connection behavior.

No build, smoke test, benchmark, or throughput claim was made in this review.
The recommendation is to evaluate the focused proof, not to adopt Gom as the
framework's database dependency.

## Integration boundary to validate

This is a native-server candidate, not a client framework dependency. Keeping
it server-only avoids adding its GLib/GObject/Dex implementation to browser
Wasm. Actual backend build/runtime footprint was not measured. Server-Wasm and
Cloudflare compatibility remain separate host-profile questions.

The proof should include how Gom's executor/completion context interoperates
with Gandr's libuv reactor. Goose application code should receive owned typed
results and canonical task outcomes, not GObject/GValue/Dex references or
escaping function callbacks. A small C dispatcher/handle bridge may be needed;
the existing WebIDL browser binding generator is not a ready-made Gom binding.
Do not assume dropping a future cancels an already running database write.
