# Gom 2 feasibility note

The pinned Gom 2 source review is in `docs/design/c-orm-alternative-evaluation.md`.
This environment does not provide the required native development packages:

```text
pkg-config --modversion gio-2.0  -> Package gio-2.0 was not found
pkg-config --modversion libdex-1 -> Package libdex-1 was not found
```

The checked Gom source requires GLib/GIO/GObject 2.84+, libdex 1.2+, and
optional `pgsql-glib-1`. No broad host installation was attempted. Therefore
this B162 slice keeps its SQLite adapter explicit and synchronous while proving
the typed Goose layer and actual parameterized SQLite execution. A Gom proof
should be a separate follow-up once those dependencies can be supplied in an
isolated environment; it must preserve B003 ownership and stale-result rules.
