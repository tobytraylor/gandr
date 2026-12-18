fn App() {
    signal id = 17;
    signal result = loadProfile(id);
    return
    <p>{result}</p>
    ;
}
