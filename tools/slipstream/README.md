# Local Slipstream tooling

This is optional contributor tooling for bounded layered-workspace trials. It
is not a runtime dependency of Gandr applications and never deploys remotely.

The vendored archive and receipt are pinned to Slipstream commit
`5d07e7fc39f2704d2ed90358b981865a5bb9b807` and SHA-256
`049f2f2d7e3ddd2d3ed9c68d60073e07455718a0d6737bc13f9abac9902e309f`.

Install dependencies with `npm install --ignore-scripts`. Start the explicit
local engine from the Gandr project root with `npm run slipstream:engine`; it
uses only `127.0.0.1:5392` and persists state under ignored `build/slipstream`.
Use the installed `slipstream` command separately for setup/doctor and bounded
local attempts. See `node_modules/slipstream/docs/local-engine.md` and the
bundled skill for the coordinator/worker contract.
