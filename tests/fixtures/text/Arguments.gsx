fn App() {
    signal query = "é🪿";
    signal result = twin(query);
    return (
        <p>{result}</p>
    );
}
