# LSP diagnostic provenance

The compiler's JSON diagnostics are the source of truth for source provenance.
The LSP adapter preserves that information without changing the primary
document's range when an error originates in an included or imported file.

Each diagnostic carries the existing `help` and `excerpt` objects under the
standard LSP `Diagnostic.data` field. An included-file error additionally uses
standard `Diagnostic.relatedInformation` with the validated source URI and a
UTF-16 range. The primary range remains a zero-length range when the error is
not in the open document; the message retains the existing `(in path:line)`
context for clients that do not display related information.

The adapter only emits related information when the compiler supplied a
trusted file, positive line/column, and valid UTF-8 excerpt. Unknown locations
remain message-only, and no range is fabricated in the open document.
