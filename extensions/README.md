# First-party extensions

Optional first-party application batteries live here: authentication,
database, internationalization, prompts, search and UI. Their namespaces,
public APIs and generated `build/packages/<name>` outputs remain stable while
the physical source roots are separated from core packages.

This directory is a source boundary only. It does not add a plugin engine,
registry, manifest format or dependency solver.

Consumers and extension authors can start with
[build configuration and extensions](../docs/learn/building/development.md#include-an-extension).
It distinguishes current source imports/scaffold overlays and package-specific
generators from the future B110 build-task contract.
