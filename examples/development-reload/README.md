# State-preserving development rebuilds

Create a project with `gandr new /tmp/reload-demo`. Keep its generated
`build.goose`, replace `src/App.gsx` with the file shown here, and add
`helpers/scales.goose` at the project root. These are the actual sources used
by the coordinator's browser proof.

To try stylesheet refresh too, create `app.css` before starting the server.
Start the opt-in scalar development session:

```sh
cd /tmp/reload-demo
GANDR_DEV_STATE=1 gandr dev --watch
```

Open http://localhost:5590 and click Increment until Count is 7. Change
`count * 2` to `count * 3`: the coordinator rebuilds and restarts the backend,
and the browser keeps Count at 7 while Doubled becomes 21. Editing the imported
helper also triggers a rebuild. A syntax error leaves the previous backend
and browser values available; repair the source to resume rebuilding.

Editing `app.css` uses stylesheet refresh without restarting the backend.
This walkthrough requires the local CLI, so the documentation viewer shows
source without an embedded runtime preview. It covers one synchronous scalar
root; it does not migrate backend resources or async, effect, keyed or rich state.
