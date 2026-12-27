struct Profile {
    id: i64,
    enabled: bool,
    label: string
}

async fn loadProfile(id: i64) -> i64 {
    let profile = Profile {
        id: id,
        enabled: true,
        label: "release"
    };
    return getProfile(profile);
}
