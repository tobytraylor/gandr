# GSX and CSS formatting

The Goose-written [GSX formatter](formatter.goose) preserves source tokens,
comments, literals and compiler-normalized template text while applying
structural layout and a preferred line width. The [CSS formatter](css_formatter.goose)
formats ordinary CSS. Neither is a full language/type validator. Native Goose
source formatting remains the upstream Goose compiler's `format` command.

Contributor entry points remain `scripts/gsxfmt` and `scripts/gcssfmt`.
The GSX engine is also used by the thin VS Code formatting adapter. See the
[formatting contract](../../docs/design/formatting.md) for supported settings,
preservation guards and focused checks.
