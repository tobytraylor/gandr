// Server-only source for RecordParameters.gsx.
server async fn getProfile(profile: Profile) -> i64 {
    return profile.id;
}
