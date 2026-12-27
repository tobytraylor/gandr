fn App() {
    signal count = 0;
    signal doubled = count * 2;
effect(doubled) { value => print(value); }

    return (<p>{doubled}</p>);
}
