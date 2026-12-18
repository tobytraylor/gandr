# Gandr ToDo

A complete browser-persistent application built with Gandr's experimental client
collection profile. The GSX component and ordinary Goose helpers own tasks,
filtering, serialization and mutations. Browser code supplies DOM/input/storage
capabilities and loads the Wasm module.

From the repository root:

```sh
python3 examples/apps/todo/build.py
make build
make run
```

Open [the application](http://localhost:5575/apps/todo/) or its
[project example](http://localhost:5575/examples/todo). The first command builds
the application by itself; `make build` additionally builds the native host and
website. Node is needed for browser tests, not application building or hosting.

`app.json` selects the real compiler inputs, output directory and Wasm memory
limit. `App.gsx`, `helpers.goose` and `style.css` contain the application;
`todo_server.goose` integrates its static assets into the native Goose host.
The website reads these actual files for its code views.

Add a title with the Add button, edit it inline, complete or delete tasks, filter
All/Active/Completed, and clear completed tasks. Valid changes persist across
reloads using the versioned browser-storage key `gandr.todo.v1`. Goose validates
the bounded saved data before creating rows. Malformed data falls back to an
empty list. Titles have a 256-byte UTF-8 limit, at most 200 tasks are admitted,
and the saved payload is bounded to 8 KiB; changes beyond those bounds are
rejected. Unavailable browser storage leaves tasks in the current tab and logs
a diagnostic. Cross-tab live synchronization is not provided.

This first application is client-rendered, hosted by the native server, and uses
browser persistence. It has no database/backend task persistence or collection
SSR/resumption. It does not complete general stores, forms, effects or module
imports. `serve.py` is an isolated static test host on reserved port 5590.

```sh
node tests/todo_capabilities.mjs
node tests/todo.mjs
```

The application example is a repository project, not an independently installable
Gandr distribution; CLI/distribution work remains B082.
