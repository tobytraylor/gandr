# Async dependency ordering

Six small standalone GSX programs exercise the current async-function profile.
The website reads these exact files for the async-dispatch guide and example
file viewer. Each App is a separate program, not a module to combine with the
others. There is no interactive preview because these demonstrate execution
order rather than a UI.

Run `python3 tests/async_dependencies.py` to compile and execute each natively
and as Wasm. The ordinary-Goose fixture controls completion order through the
real generated task model. Reports and actual output go to
`build/async-dependencies/`; historical results are not overwritten.

- Wrapped: a pending synchronous helper argument does not block a later
  independent declaration. The helper itself receives a ready value.
- Pipeline: downstream work starts when its own input is ready, while an
  unrelated sibling remains pending.
- Arguments: independent arguments to one synchronous helper start together.
- Sequenced: explicit await holds later statements.
- Branch: only the selected branch starts after its condition resolves.
- Joined: completion joins unused owned work and observes its failure.

`fetchNumber` is an external capability with an eventual integer result, using
the adapter in `examples/async/capabilities.goose`. The tests use in-memory
controlled replies, not real HTTP latency or a benchmark. A value returned from
one request can be a later request's input; numeric labels are not durations.
