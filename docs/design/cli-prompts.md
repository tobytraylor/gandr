# Native Goose prompt library — selection and reuse review

December16, 2026. B296 first native slice implemented under
`packages/prompts/prompts.goose`; it supports text, confirmation and
single-select questions through an injected input session. B296 supports B295
source-backed scaffolding, and the Gandr CLI now connects it through opt-in `gandr new --interactive`.

## Reference API

Use [Clack](https://bomb.sh/docs/clack/extensions/prompts/) as the primary feature
and interaction reference: a short sequence of typed questions, a consistent
transcript, explicit cancellation and status output. Adapt this to ordinary
Goose rather than introducing JS objects, Promise dependencies or a GSX DSL.
Inquirer's custom-prompt testing approach is a useful internal reference; it
does not justify a second public prompt API.

Questionnaire target beyond the implemented first slice: password and multiselect;
richer validation, intro/outro and status/progress. Text, confirmation, single select and defaults are implemented; the rest remain planned.
Autocomplete, path/date/multiline widgets and richer task/group helpers are
later candidates, not prerequisites for the first scaffold.

Question results must distinguish accepted values, cancellation, end of input
and I/O failure. Empty text and false are valid answers, not error sentinels.
Use owned text and typed option values. Cancellation must restore terminal
settings. The prompt session preserves terminal scrollback and uses ordinary
Goose calls; no reactive framework runtime is required. The compiled API proof
is available in `packages/prompts/examples` and `tests/prompts.py`.

The CLI's noninteractive flags and question flow feed the same scaffold option
validation. Missing answers in a noninteractive run must not silently enable
extensions or hang waiting for a terminal. Provide plain/accessible output,
NO_COLOR handling, an explicit I/O backend and deterministic headless fixtures.
Keep terminal OS mechanics behind a small platform adapter; do not require
consumer Node, Python or a contributor toolchain manager.

## Ecosystem discovery

Two relevant directories exist:

- [Awesome Goose](https://github.com/carabistouflette/awesome-goose), with a
  [searchable site](https://carabistouflette.github.io/awesome-goose/).
- [Goose Index](https://github.com/safdafang/goose-index), which records separate
  platform/compiler build observations. These are discovery evidence, not our
  own runtime qualification.

No Clack/Inquirer-style questionnaire package was found in the reviewed
directories and searches. This is a search result, not a claim that none exists.
Both our pinned standard library and current upstream os.goose expose basic
line/stdin reading and stdout/stderr writing, not the complete question UI.

## Existing components

| Candidate | Reviewed fit and limit |
| --- | --- |
| [goose-terminal](https://github.com/carabistouflette/goose-terminal) | Pure Goose styled output, tables, progress/spinner frames and optional POSIX detection/writes. It does not collect answers. Its byte-escaping renderer escapes Unicode too, so it cannot directly supply Clack-style Unicode presentation. Apache-2.0. |
| [goose-tui](https://github.com/ZHENGSY/goose-tui) | Immediate-mode cell renderer, input/list widgets, key decoding, Unicode width and headless fixtures. POSIX only. Its session enters an alternate screen and disables normal terminal handling; source explicitly notes terminal restoration is not guaranteed after a signal kills the process. Useful candidate components, not a ready wizard session. Apache-2.0. |
| [goosebox2](https://github.com/tyyuuii/goosebox2) | Termbox2-style cell buffers, input decoding, Unicode handling and POSIX/Windows C adapter. A larger terminal foundation; no high-level questionnaire API identified. MIT. Runtime and compatibility remain unverified here. |
| [goose-tercontrol](https://github.com/scott-hamp/goose-tercontrol) | Basic native terminal controls, not a questionnaire. GPL-3.0; no code adopted. |
| [goose-argparse](https://github.com/carabistouflette/goose-argparse) | Ordinary flag parsing, not interactive questions. It may inform CLI option integration; its documented limits include no subcommands or required-option policy. Apache-2.0. |

The January 1 recheck found [Loon v0.7.1](https://github.com/nicodes/loon/tree/v0.7.1)
in the [Goose Index](https://safdafang.github.io/goose-index/p/nicodes-loon/).
Its MIT-licensed list widget exposes selection movement and draws into a cell
frame. The live session supports an inline viewport and selects a POSIX or
Windows backend through a generated Goose import. The tag uses OS calls via
Goose externs and the index reports Goose v2026.6 build passes on Linux, macOS
and Windows. Gandr has not run a Loon terminal session. For an arrow-key
scaffold picker, qualify the inline session with our existing prompt API and
numbered fallback before choosing a backend. Gandr already ships goose-terminal
for colored build output and progress.

Prefer qualifying useful existing input/rendering components before duplicating
them. Preserve Clack-like inline transcript behavior instead of adopting a full
alternate-screen application loop. Do not select a backend solely because it
typechecks or appears in a directory.

## Local evidence

Sources and source-review metadata are under build/research/goose-prompts.
No downloaded package code was run. Offline typechecking with the pinned Goose
v2026.5 compiler passed for:

- goose-terminal: 9f00a40fc1f66520f723c28dab27861924ab181c.
- goose-tui: 7b81deea650e85efaff946513c849fc9d23ad228.

compatibility.json and per-library logs record the checks. They do not prove
PTY behavior, cancellation recovery or cross-platform execution. The downloaded
Goosebox2 and TerControl READMEs/licenses support the inventory, not an adoption
decision. The reusable package now lives under `packages/prompts` as ordinary
Goose, separate from Gandr's component/runtime implementation. It uses no
reviewed external terminal package: goose-terminal supplies output but not
question collection, while goose-tui uses an alternate screen that would break
the inline-scrollback contract.

## Implemented first slice

`prompts::Session` owns copied input bytes, a cursor and an inline transcript.
The caller initializes it from a TTY read, pipe or fixture and calls the same
`prompts::text`, `prompts::confirm` or `prompts::select` API. `init_native`
selects the line-oriented native backend; it writes and flushes each prompt
before blocking on stdin. Each returns a typed
`Result` with `Accepted`, `Cancelled`, `EndOfInput` or `Invalid` status. Empty
text can resolve to a default, empty required text is invalid, confirmation
accepts yes/no forms, and selection accepts a numbered choice or exact option
label. Ctrl-C in the injected stream produces `Cancelled`; no terminal mode is
changed by the package. `Result.value` and `Result.index` are meaningful for
accepted answers, `Result.bool_value` carries confirmation, and
`Session.transcript` is caller-owned inline output.

`tests/prompts.py` compiles and runs the Basic, Conformance, Native,
`NativeEof` and `NativeIoError` Goose examples with the pinned native compiler.
The proof feeds the
native program one line at a time through a pipe and waits for each flushed
prompt before sending the next answer. It exercises accepted/default,
cancelled, clean EOF, closed-input I/O failure, invalid confirmation and
invalid selection paths. It writes only under
`build/scaffold-extensions/prompts`.


## Native scaffold integration — December17

`gandr new --interactive` asks for a directory (default `gandr-app`), template
(default `minimal`), the UI Button overlay for minimal projects, then confirmation.
A supplied PATH, `--template`, or `--with=ui` fills the corresponding answer;
`--with=ui` implies minimal if no template was supplied. The filesystem-site
choice does not offer an unsupported UI combination. Ordinary `new PATH` stays
noninteractive and requires no terminal. Explicit interactive mode also accepts
piped answers, making scripted proofs possible; EOF never accepts an answer.

`tools/scaffold_questions.goose` owns the questionnaire using `packages/prompts`.
`scaffolding::valid_selection` is shared by the flags, questions and copier.
All answers are collected before copying; no, cancellation, EOF and invalid
answers leave the destination untouched. Declining exits0, cancellation130,
EOF/I/O1, invalid answers/options2. Normal destination/source checks still run
at the copy boundary. Terminal modes and alternate screens are not changed.

Rechecked both [Awesome Goose](https://github.com/carabistouflette/awesome-goose)
and [Goose Index](https://github.com/safdafang/goose-index) for this increment.
The previously source-reviewed output/TUI candidates still do not establish a
compatible questionnaire replacement; reuse our already qualified prompts and
community argparse rather than adopting another terminal layer. No broad
migration or new third-party dependency is needed.

`tests/interactive_scaffold.py` proves actual canonical source copies, filled
flags, defaults, rejection/cancellation and stepwise native PTY input. Installed
mode additionally checks/builds a UI project with Python/Node absent from PATH.
Evidence: `build/interactive-scaffold`. Passwords, multiselect, richer validation
and cross-platform/signal polish remain follow-up scope under B296/B150.
