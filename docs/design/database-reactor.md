# SQLite tasks on the native reactor

B180–B182 connect the optional `packages/db` adapter to native generated server
reads, without a database-specific language keyword or browser SQL implementation.

`db_async_use_loop` attaches the native worker to the HTTP reactor's libuv loop
before initialization. CLI programs retain their private loop. External service
never calls `uv_run`; after-work completion wakes the reactor, and Goose owner
polling reads the typed outcome. `packages/db/reactor/db_reactor.goose` maps
bounded request identities/tags to canonical task handles. Cancellation releases
publication authority while worker storage survives until acknowledgement.

The current package admits one connection and two jobs, with copied input/result
buffers. `close_ready` is a nonblocking drain check for external-loop owners;
blocking `finish`/`close` remain CLI conveniences. Cancelling a write is not a
rollback guarantee. The server fixture seeds two rows sequentially for stable IDs.

`examples/database_reads` uses a generated `server async fn loadUser` during SSR
and browser refresh. The private `selectUser` adapter submits operation16 through
`--native-host`. A schema-generated native DTO encoder emits the same strict owned
record format used by public RPC; browser code contains only the public function.
Missing rows return `found = false`. SSR is no-store and completed state resumes
without refetch. No durable storage, pooling, transactions, migrations, permission
policy, general ORM or streaming SSR is supplied by this bounded proof.

Build with `python3 examples/database_reads/build.py`, then the standard reactor
build. SQLite development headers/library are resolved by packages/db/build.py;
its generated dependencies.json records selected input hashes and build environment.
Do not put machine-specific paths in source .build files. Focused checks are
packages/db/check_reactor.py, tests/native_results.py and
tests/database_reads_browser.mjs. Broader production/hardening work stays in
B025/B150 rather than extending this proof into an exhaustive edge-case project.
