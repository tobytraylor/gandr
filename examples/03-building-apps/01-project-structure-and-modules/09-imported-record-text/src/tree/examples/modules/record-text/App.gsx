import people from "helpers";

fn ProfileView(profile: people::Person) {
    return (
        <p>{profile.title} ({profile.visits})</p>
    );
}

fn App() {
    signal seed = 0;
    signal profile = people::profile(seed);
    return (
        <main>
            <button onClick={() => seed = seed + 1}>Next</button>
            <button onClick={() => seed = seed}>Repeat</button>
            <ProfileView profile={profile} />
        </main>
    );
}
