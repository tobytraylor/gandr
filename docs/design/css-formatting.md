# CSS formatting

`gcssfmt` is the conservative Goose-written formatter for ordinary CSS used
by Gandr projects. It normalizes block boundaries, declaration colons and
indentation while preserving comments, quoted strings, URLs, custom-property
payloads, selectors, `calc(...)` expressions and at-rule structure.

The formatter accepts CSS on stdin or `.css` files, supports `--check`,
`--indent-width`, `--tabs` and `--stdin-filepath`, and uses atomic writes for
file mode. `--check` reports paths that would change and exits non-zero. The
formatter refuses malformed strings/comments and leaves the input untouched;
it does not introduce a styling DSL or require Node.

This is a structural formatter for the modern CSS subset used by the website,
not a CSS parser or validator. It intentionally avoids risky rewrites of
unsupported constructs. Formatting is verified to be idempotent and its
focused fixture checks protected token/value bytes.
