struct Profile { name: string, age: i64 }

fn ProfileEditor<onSave: fn(Profile)>(profile: Profile) {
    return (
        <button
            onClick={() => onSave(Profile { name: "Bea", age: 38 })}
        >Save profile</button>
    );
}

fn App() {
    signal profile = Profile { name: "Ada", age: 37 };
    fn save(next: Profile) { profile = next; }
    return (
        <main>
            <ProfileEditor profile={profile} onSave={save} />
            <p>{profile.name} ({profile.age})</p>
        </main>
    );
}
