struct Profile { name: string, age: i64 }

fn App() {
    signal profile = Profile { name: "Ada", age: 37 };
    effect(profile) { value => print("profile-age=", value.age); }
    return (
        <main>
            <button
                onClick={
                () => profile = Profile { name: "Bea", age: 38 }
                }
            >Update profile</button>
            <button
                onClick={
                () => profile = Profile { name: "Bea", age: 38 }
                }
            >Repeat profile</button>
            <button
                onClick={
                () => profile = Profile { name: "Cam", age: 38 }
                }
            >Rename profile</button>
            <p>{profile.name} ({profile.age})</p>
        </main>
    );
}
