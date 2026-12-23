fn LocaleProvider(locale: i64, children: Children) {
    return
    <section>{children}</section>
    ;
}

struct RecordLocale { code: i64 }

fn RecordProvider(locale: RecordLocale, children: Children) {
    return
    <section>{children}</section>
    ;
}

fn RecordGreeting() from(locale: RecordLocale) {
    return
    <p>Record locale: {locale.code}</p>
    ;
}

fn Relay(children: Children) {
    return
    <div>{children}</div>
    ;
}

fn LocalWrapper(children: Children) {
    let locale = 99;
    return
    <aside>{children}</aside>
    ;
}

fn Greeting() from(locale: i64) {
    return
    <p>Locale: {locale}</p>
    ;
}

fn PrimitiveProvider(label: string, active: bool, children: Children) {
    return
    <section>{children}</section>
    ;
}

fn PrimitiveGreeting() from(label: string, active: bool) {
    return
    <>
        <p>Label: {label}</p>
        <p>Active: {active}</p>
    </>
    ;
}

fn App() {
    signal outer = 1;
    signal inner = 2;
    signal record = RecordLocale { code: 8 };
    signal label = "Ada";
    signal active = false;
    return <>
        <LocaleProvider locale={outer}>
            <Relay>
                <LocaleProvider locale={inner}>
                    <LocalWrapper>
                        <Greeting />
                    </LocalWrapper>
                    <button onClick={() => inner++}>Inner</button>
                </LocaleProvider>
            </Relay>
            <button onClick={() => outer++}>Outer</button>
        </LocaleProvider>
        <RecordProvider locale={record}>
            <RecordGreeting />
            <button onClick={
                () => record = RecordLocale { code: record.code + 1 }
            }>Record</button>
        </RecordProvider>
        <PrimitiveProvider label={label} active={active}>
            <PrimitiveGreeting />
            <button onClick={() => label = "Bea π 🪿"}>Label</button>
            <button onClick={() => active = !active}>Active</button>
        </PrimitiveProvider>
    </>;
}
