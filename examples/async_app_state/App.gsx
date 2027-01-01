import.RouteA;
import.RouteB;

fn App() {
    signal loaded = loadValue(1);
    signal shared = 0;
    signal active = false;
    fn increment() { shared++; flush(); }
    return
    <main>
        <h1>Shared application state views</h1>
        <button onClick={() => shared++}>{shared}</button>
        <button onClick={() => active = !active}>Switch view</button>
        <Show when={active}>
            <RouteB value={shared} increment={increment} />
        </Show>
        <Show when={!active}>
            <RouteA
                value={shared}
                remoteValue={loaded}
                updated={shared > 0}
                increment={increment}
            />
        </Show>
        <p class="loaded-root">{loaded}</p>
        <button onClick={() => refresh(loaded)}>Refresh value</button>
    </main>
    ;
}
