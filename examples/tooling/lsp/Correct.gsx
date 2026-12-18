fn App() {
    signal count = 0;
    return
    <button onClick={() => count++}>{count}</button>
    ;
}
