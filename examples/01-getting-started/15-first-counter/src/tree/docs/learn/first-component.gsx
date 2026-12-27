fn App() {
    signal count = 0;
    return (
        <button onClick={() => count++}>
            Clicked {count} times
        </button>
    );
}
