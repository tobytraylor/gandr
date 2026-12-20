---
title: "Typed ORM / Extensions / Gandr"
description: "An experimental Goose database package with schema-generated types and parameterized SQLite operations."
eyebrow: "EXTENSIONS / ORM"
---

# Typed ORM

Optional extension · use this package, another library, or your own implementation.

A small first step toward schema-checked queries in ordinary Goose.

## Current status

**Experimental native proof · extensions/db/**

The separate database subproject explores schema-generated record and column types, checked query arguments and owned query results. It is not a released ORM or an available browser database API.

## What the proof covers

[Read the typed insert and lookup example →](../../../extensions/db/smoke.goose)

A small users schema, parameterized SQLite insert and lookup, and typed result selection. Focused checks execute the native example and verify that invalid column or value types fail compilation.

Application data is copied into Goose-owned storage. This initial execution adapter is synchronous and native-only; it must not run on the HTTP reactor thread.

## Owned asynchronous tasks

The separate native task adapter moves SQLite work to bounded libuv workers, copies inputs and owned results, and preserves cancellation-safe job lifetimes. Its schema and parameterized SQL still come from the generator.

[Explore asynchronous queries and cancellation →](../../../extensions/db/async/AsyncSQLite.goose) · [Learn the task boundary →](async-tasks.md)

Cancelling result delivery does not promise rollback of a write already running. The CLI proof remains available alongside the shared-reactor server-read example below.

## Server reads and SSR

The same generated server function now serves native SSR and browser refresh from a real SQLite lookup. Native workers share the reactor loop; request completion carries an owned typed row back to the component.

[Run the SQLite server-read example →](../../../examples/database_reads/DatabaseReads.gsx)

The demo uses one in-memory connection and two bounded jobs. Missing rows are explicit data; completed state resumes without refetch. Capacity and storage remain deliberately limited.

## What remains

Persistent application storage, transactions, migrations, broader query composition, joins and broader database-backed application support are separate work. The existing server-action demonstration still stores data in process memory.

Gom 2.x is a researched C ORM candidate. Its GLib/GObject/libdex dependencies are not supplied by this proof, and Gom is not integrated or adopted.

## Influence and package boundary

[Drizzle](https://orm.drizzle.team/docs/select) informs schema-derived types and checked query authoring. Gandr's implementation belongs in the separate Goose package, with its generated files under build/packages/db/.

The database layer runs on the server. Browser code uses generated typed server-function interfaces; SQLite and the native capability adapter stay on the server.

[Typed database proof →](../../design/release-plan.md) · [Database adapters →](../../design/release-plan.md)
