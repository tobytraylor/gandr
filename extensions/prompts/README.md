# Native Goose prompts

This package is the first B296 slice: inline text, confirmation and
single-select questions with defaults and explicit `Accepted`, `Cancelled`,
`EndOfInput`, `IoError` and `Invalid` outcomes. The caller supplies input bytes through a
`prompts::Session` for deterministic fixtures, or uses the native line backend
by calling `init_native(session)` before the same `text`, `confirm` and
`select` functions. It writes each prompt,
flushes stdout, then reads one line from stdin. Clean EOF is distinct from the
adapter's I/O-failure result.

The package preserves terminal scrollback and does not enter an alternate
screen. Confirmation returns a typed `bool_value`; text and selection return
owned bytes/indexes. It has no Node, Python, JavaScript or reactive-runtime
dependency.
Password, multiselect, validation callbacks, terminal editing and platform
TTY control remain later work. The API is informed by Clack's inline question
flow while remaining ordinary Goose; the reviewed Goose terminal/TUI projects
did not provide a suitable questionnaire API to adopt.

Gandr uses this API for opt-in `gandr new --interactive`; the questionnaire
shares template/extension validation with ordinary noninteractive flags.
