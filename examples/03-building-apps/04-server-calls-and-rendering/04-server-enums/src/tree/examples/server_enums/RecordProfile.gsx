import messages from "./messages";

struct Profile { locale: messages::Locale, visits: i64 }

fn App() {
    signal profile = Profile { locale: messages::Locale.en, visits: 2 };
    return <main>
        <p>{profile.visits}</p>
        <p>{profile.locale}</p>
        <button onClick={() => update(profile) { draft =>
            draft.locale = messages::Locale.es;
            draft.visits = profile.visits + 1;
        }}>Update</button>
    </main>;
}
