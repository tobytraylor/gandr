# Bounded LSP multiple diagnostics

The compiler LSP performs a narrow preflight after parsing a document and
before lowering its reachable zero-prop root. It walks reachable component
trees and reports each definite unknown component tag or component prop name as
a separate standard LSP diagnostic. Prop names reuse the normal component
declaration metadata, including generic callback props and named `Children`
parameters; the LSP does not build a second prop or type analyzer. Existing
intrinsic tags, built-in GSX components, declared props and unreachable
declarations are not reported by this preflight.

The preflight is capped at 64 collected entries and a 48 KiB aggregate
collected-record budget, so one source cannot exhaust the LSP worker's bounded
capture buffer. Each record first retains its complete excerpt. If that full
record would exceed the remaining budget (or the per-record bound), it is
represented by a compact record with the trusted location, repair code/help,
and an exact internal UTF-16 point when the source prefix is valid UTF-8; the
excerpt is omitted rather than partially truncated. Invalid UTF-8 does not
produce a fabricated related range. Collection stops before the next complete
record would exceed the budget. This is an editor recovery bound, not a claim
that general compiler recovery is complete. The native analysis-output capture is
bounded independently at 512 KiB; the 48 KiB limit applies to collected records
before standard LSP framing and response fields are added.

This is not parser or type recovery. Malformed syntax and lowering failures
remain fail-fast and produce one diagnostic. The CLI's format-1 JSON and text
contracts also remain fail-fast; only the LSP publishes the collected array.
Each collected entry uses the existing source file, line, Unicode-codepoint
excerpt, repair hint and the matching `GSX001` or `GSX002` guide. Included-file
errors retain their source provenance through LSP `relatedInformation`. The
LSP adapter converts each entry to its normal UTF-16 range. The normal CLI
remains fail-fast; parser, type, and general lowering recovery are still
outside this bounded preflight.
