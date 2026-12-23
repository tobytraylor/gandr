struct Address { count: i64 }
struct Profile { address: Address }

fn readCount(id: i64) -> i64 {
    let profile = Profile { address: Address { count: id } };
    return profile.address.count;
}

async fn App(id: i64) -> i64 {
    return readCount(id);
}
