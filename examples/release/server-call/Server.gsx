// Server-only source. This declaration becomes a typed RPC entry.
server async fn getProfile(profile: Profile) -> i64 { return profile.id; }
