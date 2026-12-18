fn TextArea() {
    signal text = "First line\nSecond π <&>";
    return (
        <main>
            <label>Notes<textarea
                    value={text}
                    onInput={(event) => text = event.currentTarget.value}
                />
            </label>
            <p>{text}</p>
            <button onClick={() => text = "Reset\n東京 & <>"}>Reset text</button>
        </main>
    );
}

fn App() { return (
        <TextArea />
    );
}
