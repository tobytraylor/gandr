# Incremental LSP document synchronization

The Gandr language server advertises LSP incremental synchronization for GSX
documents. A `didChange` notification may contain one or more ordered ranged
edits, and each later range is applied to the result of the preceding edit.
Ranges use the negotiated UTF-16 coordinates, including CRLF and non-BMP text.

The compiler validates every range against the current in-memory source before
committing the document. An out-of-bounds range, a position inside a surrogate
pair, invalid replacement UTF-8, or a result over the document limit rejects
the complete notification and preserves the last valid source. Full-document
changes remain accepted for clients that do not use incremental sync. Version
numbers remain monotonic, and stale notifications do not replace a newer
overlay or trigger a recheck.

This is transport synchronization only. It does not add parser recovery or
make semantic analysis incremental; the compiler still rechecks affected open
documents through its existing bounded analysis workers.
