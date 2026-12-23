import enum_record_helpers from "./enum_record_helpers";

fn App() {
    signal seed = 1;
    signal profile = enum_record_helpers::makeProfile(seed);
    signal bumped = enum_record_helpers::bump(profile);
    return (
        <main>
            <p>{bumped.count}:{bumped.mode}:{bumped.label}</p>
            <button onClick={() => seed = -seed}>Next</button>
        </main>
    );
}
