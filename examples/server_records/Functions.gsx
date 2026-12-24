struct Profile {
    count: i64,
    label: string,
    active: bool
}

async fn roundTrip(seed: i64) -> Profile {
    let profile = Profile {
        count: seed,
        label: seed == 3 ? "東京": "π 🪿",
        active: seed >= 4
    };
    return echoProfile(profile);
}
