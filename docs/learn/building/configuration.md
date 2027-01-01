---
title: "Application configuration / Gandr"
description: "Configure the application build, prerendered routes, assets and native development host."
eyebrow: "BUILDING APPS"
---

# Application configuration

An application uses executable Goose in `build.goose` as its build
configuration. The installed CLI compiles and runs it, then validates the
resulting selection before building the application. You can use Goose values,
loops and helper functions to assemble that selection.

## Start with the selected template

The filesystem-site starter writes this selection to
`build/gandr/build-selection`:

```text
profile=filesystem-site
routes=routes
shared=components.gsx
```

Keep the generated selection under `build/`; edit `build.goose` rather than
maintaining a second configuration file. The configured paths are relative to
the application root and must resolve to supported existing inputs.

## Select build inputs

| Selection field | Meaning |
| --- | --- |
| `profile` | `filesystem-site` for discovered routes, or `resumable` for a single entry. |
| `routes` | Route directory for `filesystem-site`. |
| `shared` | Shared GSX definitions for `filesystem-site`. |
| `entry` | GSX input for the `resumable` profile. |
| `workers` | Native `resumable` workers,1–16; default1. Multi-worker builds exclude DB/auth and watch mode. |
| `prerender` | A discovered URL to generate during the build; may be repeated. `*` selects all routes. |
| `css` | Optional stylesheet path used by the development workflow. |
| `host` | Optional Goose source entry for an application-supplied native host. |
| `inputs` | Advanced generated compiler-input description used by build integrations. |

Unknown fields and duplicate singleton fields are errors. The single-entry
profile accepts its entry selection rather than the filesystem-specific fields.
Declaring an arbitrary Goose variable does not activate a compiler option:
the configuration must produce one of the supported selection fields.

## Generate static pages

Add `prerender` entries in `build.goose` to choose static HTML by final URL.
This complete executable configuration selects two routes:

<!-- gandr:example {"ref":"DocRoutePrerender"} -->
```goose
import std;
import os;

fn main() {
    var selection: u8[>..] = [];
    selection.append("profile=filesystem-site\nroutes=routes\nshared=components.gsx\n");
    for path in ["/about", "/counter"] {
        format(selection, "prerender=", path, "\n");
    }
    assert(write_file_atomic("build/gandr/build-selection", selection));
}
```
<!-- /gandr:example -->

[`gandr build`](../../reference/compiler.md#build-and-check) generates the
selected HTML while other pages remain request-rendered. Interactive static
pages still activate their matching browser Wasm. Unknown, duplicate or
overlapping selections fail the build.

[`gandr export`](../../reference/compiler.md#build-and-check) creates the
static directory and hosting manifest. See [rendering modes](rendering.md) for
output paths, mixed static/server hosting, and host requirements.
Development watch builds use request-time rendering rather than rerunning
production prerender work on every edit.

## Select native application workers

The single-root `resumable` host can run independent Goose workers on one
loopback listener. Add `workers=2` to the selection written by `build.goose`:

```goose
import std;
import os;

fn main() {
    assert(write_file_atomic("build/gandr/build-selection",
        "profile=resumable\nentry=src/App.gsx\nworkers=2\n"));
}
```

Run [`gandr build`](../../reference/compiler.md#build-and-check) from the project root. The resulting native executable uses
that worker count. New connections are assigned round robin among available
workers; keep-alive requests remain on the same worker. Program globals and
response/codec workspaces are private to each worker. They are not a shared
application database. Omit `workers` to keep the default single-worker host.

The first multi-worker profile rejects first-party DB/auth integrations,
filesystem-site builds and watch mode. Shared-service integration and general
async/streaming application hosts remain pending. Per-owner memory budgets and
asset copies multiply with worker count; count selection is explicit rather
than automatically tuned. No throughput scaling claim is implied.

## Serve assets

Put static files in the application's top-level `public/` directory. The
current native profile captures allowed assets during the build: at most 128
files, 256 KiB per file and 4 MiB in total, with supported URL-safe ASCII paths.
Changing an asset requires a rebuild. This is bounded build-time asset
publication, rather than unrestricted request-time filesystem access.

## Configure the native development server

[`gandr dev --watch`](../../reference/compiler.md#build-and-check) runs the
development coordinator and retains the last good generation after build
failure. The native development server binds to loopback. Its default port is
5590; `GANDR_DEV_PORT` selects another port in the currently supported
5575–5599 block:

```sh
GANDR_DEV_PORT=5580 gandr dev --watch
```

The `host` selection names a custom host program; it is not a hostname or bind
address. The selection protocol does not currently expose general TLS,
reverse-proxy, bind-address or request-limit settings. Deployment-specific
capabilities belong to the chosen host or deployment adapter.

For the website's existing Cloudflare deployment, see the
[Cloudflare deployment notes](https://github.com/tobytraylor/gandr/blob/main/website/cloudflare/README.md). Those
website assembly instructions are separate from a general installed-SDK deploy
command.
