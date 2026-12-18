# Gandr UI scaffold overlay

The `ui` overlay copies the bounded `Button` primitive from `extensions/ui`,
with a caller-owned signal example and ordinary CSS. It uses the supported
relative GSX import form (`import .ui`) so the generated project passes the
normal consumer `check` and `build` commands without Node or Python.

This is a small supported scaffold combination, not the complete `extensions/ui`
library. Additional controls remain available through the standalone package.
