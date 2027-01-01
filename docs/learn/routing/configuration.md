---
title: "Router configuration / Gandr"
description: "Select a filesystem route directory and application inputs in executable Goose."
eyebrow: "ROUTING"
---

# Router configuration

Edit `build.goose` at the project root. The CLI runs it and reads the
validated build selection.

- Set `profile=filesystem-site` to enable route discovery.
- Use `routes=routes` to select the page and layout directory.
- Use `shared=components.gsx` to select shared components.
- Add `prerender=/about` for each existing URL to prerender.
- Set `host` to select an optional native host entry.

See [application configuration](../building/configuration.md) for the full
executable example and input checks. Use
[route definitions](route-definitions.md) when choosing file names and layouts.

## Router adapters and hosts

For native requests and static delivery, choose a
[rendering mode](../building/rendering.md). Application links use
[browser anchors](navigation.md). The documentation site's retained navigation
belongs to its host.

The roadmap tracks the code-defined route tree and the application history
API. [Route declarations](https://github.com/tobytraylor/gandr/blob/main/docs/roadmap/B351.md)
[Router tooling](https://github.com/tobytraylor/gandr/blob/main/docs/roadmap/B017.md)
