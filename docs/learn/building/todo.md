---
title: "Todo application / Gandr"
description: "Build and inspect Gandr's browser-persistent Todo application example."
eyebrow: "THE GANDR NOTEBOOK / APPLICATIONS"
---

# A complete application slice.

The Todo example connects a GSX component, a bounded client collection, browser storage and a real build configuration.

## Run the example

Open the [Todo application sample](../../../examples/apps/todo/README.md) to inspect the source and launch the running app. The **Code** view shows the canonical `App.gsx` and project files; **Preview** opens the generated browser application.

The project is built from `examples/apps/todo/App.gsx`, `helpers.goose`, its `app.json` configuration, build script, README and stylesheet. The website manifest records each displayed file's path and source hash.

## Browser-first persistence

The application stores a bounded, versioned payload in browser-local storage. Goose owns validation, filtering and mutations; the browser bridge supplies storage and input capabilities. Invalid or oversized saved data is discarded as an empty list. The configured limits are 200 tasks, 8 KiB of stored data and 256 bytes per title.

This is a client-only example. It does not demonstrate server rendering, a database, authentication, server functions, a general store API or production persistence. Its limits are documented in the project's README and `app.json` and remain part of the example contract.

## What to study

The `App.gsx` source shows keyed rows, signal reads, [`update(tasks) { draft => ... }`](../../reference/update.md) mutations and a narrow effect for persistence. The helper module shows the validation and serialization boundary. The [draft-update concept page](../concepts/stores.md) explains why ordinary readers remain committed while a draft is edited.

The application is evidence for the first representative-app slice, not a claim that every full-stack release requirement is complete. Follow [representative applications](../../design/release-plan.md), [reactive stores](../../design/release-plan.md) and the [release checklist](../../design/release-plan.md) for the remaining work.
