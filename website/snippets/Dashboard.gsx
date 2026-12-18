fn Dashboard(id: i64) {
    signal user = fetchUser(id);
    signal orders = fetchOrders(id);

    return (
        <main>
            <Profile user={user} />
            <Orders items={orders} />
        </main>
    );
}
