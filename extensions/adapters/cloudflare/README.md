# Cloudflare host adapter — beta website profile

`runtime.js` supplies Worker request/response, bounded bodies, timers,
in-process asynchronous demo lookups, cancellation and streamed output over the
existing Goose ABI. Generated routing, validation, typed codecs, task graphs,
rendering and application behavior remain Goose. The pinned browser runtime's
memory/text/print adapters are reused without DOM dependencies.

The current website composition/build and explicit unsupported-capability policy
are under `website/cloudflare`. This adapter does not provide native libuv,
filesystem access, SQLite or libsodium. Optional read-only file imports must be
explicitly provided as a build-captured map; unavailable files fail the read.
Unknown imports fail at instantiation. A callback trap poisons the instance.

The module uses one persistent instance per Worker isolate, request IDs and
bounded generated frames. Never treat process-global values as user-specific or
durable storage. Async host calls resume only their still-live request context;
stream cancellation retires its work, and writes are bounded by stream credit.
The static asset service runs before the Worker, except configured backend paths.

Generic application build/config integration, external service bindings, storage,
auth and broader production qualification remain tracked under B027.
