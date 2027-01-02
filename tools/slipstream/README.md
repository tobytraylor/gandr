# Local Slipstream tooling

This optional contributor tool provides private layered workspaces for bounded
local tasks. The archive is pinned to Slipstream commit
`3803a2cee547d7c33d604f6143b1e1f1dac51cab` with SHA-256
`68c79f49878ea7905f85ae290ceffd696090c9b9f706330a0792af474bb737ff`.
The archive and its receipt are in `vendor/`.

Install with `npm install --ignore-scripts`. From the Gandr root, run
`npm run slipstream -- up` in a dedicated terminal. Slipstream starts its own
loopback engine and controller on port 5392 and stores private state under
`.slipstream/`. Gandr's checked-in `slipstream.json` starts with
`templates/minimal`. The source limit is 200 files, 200 directories and 128 KiB
of UTF-8.

Run `npm run slipstream -- preflight` to check the selected source, then use
`assign` to create a worker view and obtain its handoff. Select a smaller
closure with `--include`, relative to `templates/minimal`.

The [installed assignment guide](../../node_modules/slipstream/docs/assignment-workflow.md)
covers structured reads, hash-checked writes and patches, proposal capture,
and original-request outcome recovery. Run `npm run slipstream -- down` to
stop the session gracefully. The earlier trial records remain under
`build/slipstream/`.
