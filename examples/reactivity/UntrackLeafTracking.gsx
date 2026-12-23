// untrack is a hard dependency boundary for bounded record-leaf publication.
struct Profile { name: string, age: i64 }

fn App() {
    signal profile = Profile { name: "Ada", age: 37 };
    signal offset = 5;
    return (
        <main>
            <button onClick={
                () => profile = Profile {
                    name: profile.name,
                    age: profile.age + 1
                }
            }>Age</button>
            <button onClick={
                () => profile = Profile { name: "Bea", age: profile.age }
            }>Name</button>
            <button onClick={() => offset++}>Offset</button>
            <p>{untrack(profile.age)}</p>
            <p>{untrack(profile).age}</p>
            <p>{profile.age + untrack(offset)}</p>
            <p>{profile.age + offset}</p>
            <p>{profile.name.len}</p>
        </main>
    );
}
