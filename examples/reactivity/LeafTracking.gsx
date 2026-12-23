// Bounded record-leaf invalidation keeps direct sibling reads independent.
struct Profile { name: string, age: i64 }

fn App() {
    signal profile = Profile { name: "Ada", age: 37 };
    signal offset = 0;
    return (
        <main>
            <button onClick={() => profile = Profile { name: profile.name, age: profile.age + 1 }}>Age</button>
            <button onClick={() => profile = Profile { name: "Bea", age: profile.age }}>Name</button>
            <button onClick={() => offset++}>Offset</button>
            <p>{profile.name}</p>
            <p>{profile.age}</p>
            <p>{profile.age + offset}</p>
            <p>{offset > 0 ? profile.age : profile.age}</p>
        </main>
    );
}
