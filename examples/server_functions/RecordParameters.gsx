// Shared/component source: the server declaration lives in
// RecordParametersServer.gsx and is excluded from browser Wasm.
struct Profile {
    id: i64,
    enabled: bool,
    label: string
}

async fn loadProfile(id: i64) -> i64 {
    let profile = Profile {
        id: id,
        enabled: true,
        label: "standard"
    };
    return getProfile(profile);
}
