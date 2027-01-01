# Gandr operations dashboard

A complete, deliberately bounded full-stack sample. Native Goose renders the
initial dashboard and calls server functions in process. The browser resumes
that completed state in Wasm without refetching, then uses generated typed RPC
for refreshes and input changes. Loading, Errored and natural Reveal share the
same owned task/publication machinery. No Node process hosts the application.

From a Gandr checkout root with the native Goose/Wasm toolchains, GCC and libuv:

```sh
python3 examples/apps/dashboard/build.py
build/apps/dashboard/dashboard 5590
```

Open http://localhost:5590/apps/dashboard/. The normal site also hosts it at
http://localhost:5575/apps/dashboard/, with its project code under
http://localhost:5575/samples/dashboard. The source archive must be extracted
into a Gandr checkout; it is not an independently installable distribution.

Use Refresh revenue for a same-input rerun, Adjust locally for owned local
state, and Update other panels for six concurrent RPCs. Fail revenue selects a
persistently failing input; Try again retries it and Restore revenue repairs
it. Siblings keep their DOM and local lifetime. The `/apps/dashboard/error`
URL returns a completed safe-error SSR image that also resumes without refetch.

The four metric panels import the same GSX `TargetBar` from `Charts.gsx`. Each bar compares
its current value with a fixed demonstration target. The adjacent number still
shows the full result above the target. Native HTML includes the initial bars;
the same readonly async values update them through Wasm after each refresh.

The Metric lookup panel has an ordinary owned string signal and typed text
input. Enter revenue, orders, visitors or inventory to call the same server
implementation by name. Unknown names and an empty query return no match.
Changing the query cancels superseded work; a late reply cannot replace the
current result. Input is limited to 256 UTF-8 bytes, with rejection rather than
truncation. Clear lookup sets the query to an empty string. The generated v5
RPC frame owns string arguments across suspension; its total request body is
limited to 384 bytes. This is not a search database or debounce API.

`App.gsx` is the UI; `Functions.gsx` is shared composition. `Server.gsx` and
`capabilities.goose` are native-only. `Backend.goose` supplies deterministic
100/180 ms HTTP demonstration data; there is no database, authentication,
persisted business state, mutation API or production deployment claim.
`Main.goose` runs the standalone libuv host and delegates RPC and rendering to
generated Goose. The site imports those same generated modules and backend.

`app.json` selects the supported source/build profile. `build.py` invokes the
shared framework builder; it does not implement a second compiler or runtime.
The private server helper and capability are excluded from browser dependencies;
public endpoint IDs are not credentials. Initial SSR waits for completed data;
pending-work resumption, streaming SSR and nested error escalation remain open.
