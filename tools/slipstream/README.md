# Local Slipstream tooling

This optional contributor tool provides private layered workspaces for bounded
local tasks. The archive is pinned to Slipstream commit
`14038152243e702e5857f5fd7cb1c87d69b64710` with SHA-256
`80f9afdb7b151e2d64db73a5f33cba84bfb4ceb71136a18a5dbd0f4cd976632c`.
The archive and its receipt are in `vendor/`.

Install with `npm install --ignore-scripts`. From the Gandr root, run
`npm run slipstream -- up` in a dedicated terminal. Slipstream starts its own
loopback engine and controller on port 5392 and stores private state under
`.slipstream/`. Gandr's checked-in `slipstream.json` starts with
`templates/minimal`. The source limit is 200 files, 200 directories and 128 KiB
of UTF-8.

Follow the [installed CLI guide](../../node_modules/slipstream/docs/layered-cli.md)
to snapshot source, issue an attempt, create a worker view and capture edits.
Run `npm run slipstream -- down` to stop the session gracefully. The records
from the earlier workflow remain under `build/slipstream/`.
