fn loadUsers() -> User[>..] {
    return [User { id: 10, active: true, name: gx_collection::text("π 🦆") }, User { id: 20, active: false, name: gx_collection::text("海 & <two>") }];
}
