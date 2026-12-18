# Project configuration

`ports.json` is the canonical development/test/benchmark port allocation.
`scripts/sync-ports.py` generates `build/config/ports.goose` from it; do not edit
the generated file. All project listeners remain inside 5575–5599.

General application/package/build-extension configuration is proposed under
B110, not implemented by moving this file. No new configuration DSL or plugin
API has been selected.
