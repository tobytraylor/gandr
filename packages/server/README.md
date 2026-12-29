# Server package

Generic native application, filesystem-site, transport and output-host sources
live here. The repository website host remains under `website/host/`; this
package contains reusable host machinery and preserves the existing native
transport ABI and generated outputs.

The native host uses picohttpparser with strict Gandr framing rules. Response
compression negotiates gzip/deflate through `goose-compress` and Brotli through
the host's C encoder. [Codec setup, bounds and cached module build](../../docs/design/native-server-compression.md)
describe optional runtime availability and native-only scope.
