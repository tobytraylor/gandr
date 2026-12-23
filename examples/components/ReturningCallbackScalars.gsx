fn BoolFormatter<format: fn(bool) -> bool>(value: bool) {
    return <p>{format(value)}</p>;
}

fn StringFormatter<format: fn() -> string>() {
    return <p>{format()}</p>;
}

fn MixedBool<format: fn(i64) -> bool>(value: i64) {
    return <p>{format(value)}</p>;
}

fn MixedString<format: fn(bool) -> string>(value: bool) {
    return <p>{format(value)}</p>;
}

fn StringInput<format: fn(string) -> string>(value: string) {
    return <p>{format(value)}</p>;
}

fn ZeroInt<format: fn() -> i64>() {
    return <p>{format()}</p>;
}

fn ZeroBool<format: fn() -> bool>() {
    return <p>{format()}</p>;
}

fn App() {
    signal enabled = true;
    signal amount = 3;
    signal label = "Bea π 🪿";
    fn invert(value: bool) -> bool { return !value; }
    fn currentLabel() -> string { return label; }
    fn positive(value: i64) -> bool { return value > 0; }
    fn labelFor(value: bool) -> string { return value ? label : "off"; }
    fn echo(value: string) -> string { return value; }
    fn answer() -> i64 { return amount; }
    fn enabledValue() -> bool { return enabled; }
    return (
        <main>
            <button onClick={() => enabled = false}>Disable</button>
            <button onClick={() => label = "Ada 🪿"}>Rename</button>
            <button onClick={() => amount = 0}>Zero amount</button>
            <BoolFormatter value={enabled} format={invert} />
            <StringFormatter format={currentLabel} />
            <MixedBool value={amount} format={positive} />
            <MixedString value={enabled} format={labelFor} />
            <StringInput value={label} format={echo} />
            <ZeroInt format={answer} />
            <ZeroBool format={enabledValue} />
        </main>
    );
}
