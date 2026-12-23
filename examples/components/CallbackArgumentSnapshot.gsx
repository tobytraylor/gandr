fn Child<onChange: fn(i64)>(value: i64) {
    return
    <button onClick={() => onChange(value)}>Run</button>
    ;
}

fn DoubleChild<onChange: fn(i64)>(value: i64) {
    return
    <button onClick={() => { onChange(value); onChange(value); }}>Run twice</button>
    ;
}

fn StringChild<onChange: fn(string)>(value: string) {
    return
    <button onClick={() => onChange(value)}>Run text</button>
    ;
}

fn LiteralChild<onChange: fn(string)>() {
    return
    <button onClick={() => onChange("literal π 🪿")}>Run literal</button>
    ;
}

fn BoolChild<onChange: fn(bool)>(value: bool) {
    return
    <button onClick={() => onChange(value)}>Run flag</button>
    ;
}

struct Profile { count: i64 }

fn RecordChild<onChange: fn(Profile)>(value: Profile) {
    return
    <button onClick={() => onChange(value)}>Run record</button>
    ;
}

fn App() {
    signal count = 0;
    signal seen = -1;
    signal text = "before π 🪿";
    signal seenText = "none";
    signal returnedText = "none";
    signal profile = Profile { count: 4 };
    signal seenRecord = -1;
    signal flag = false;
    signal seenFlag = true;
    fn parent(value: i64) {
        count = value;
        flush() { count += 1; }
        seen = value;
    }
    fn parentText(value: string) {
        text = value;
        flush() { text = "after"; }
        seenText = value;
        returnedText = flush() { text = "after-again"; value };
    }
    fn parentRecord(value: Profile) {
        profile = value;
        flush() { profile = Profile { count: value.count + 1 }; }
        seenRecord = value.count;
    }
    fn parentFlag(value: bool) {
        flag = value;
        flush() { flag = !value; }
        seenFlag = value;
    }
    return (
        <main>
            <p>Count: {count}</p>
            <p>Captured count: {seen}</p>
            <p>Current text: {text}</p>
            <p>Captured text: {seenText}</p>
            <p>Returned text: {returnedText}</p>
            <p>Profile count: {profile.count}</p>
            <p>Captured profile count: {seenRecord}</p>
            <p>Flag: {flag}</p>
            <p>Captured flag: {seenFlag}</p>
            <Child value={count} onChange={parent} />
            <DoubleChild value={count} onChange={parent} />
            <StringChild value={text} onChange={parentText} />
            <RecordChild value={profile} onChange={parentRecord} />
            <LiteralChild onChange={parentText} />
            <BoolChild value={flag} onChange={parentFlag} />
        </main>
    );
}
