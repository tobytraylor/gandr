fn TextInputsDemo() {
    signal text = "Gandr";
    signal message = text == "" ? "Enter some text": text;
    return (
        <main>
            <label>Text
                <input
                    type="text"
                    value={text}
                    onInput={(event) => text = event.currentTarget.value}
                />
            </label>
            <label>Notes
                <textarea
                    value={text}
                    onInput={(event) => text = event.currentTarget.value}
                />
            </label>
            <p>{message}</p>
            <button onClick={() => text = ""}>Clear</button>
        </main>
    );
}
