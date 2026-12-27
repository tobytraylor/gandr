fn TextLabel(text: string) { return (
        <p>{text}</p>
    );
}
fn OwnedTextDemo() {
    signal name = "Goose";
    signal label = name == "" ? "Empty": name;
    return (
        <main>
            <TextLabel text={label} />
            <button onClick={() => name = "Gandr"}>Change</button>
        </main>
    );
}
