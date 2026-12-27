fn App() {
    signal input = 17;
    signal user: User = loadUser(input);
    signal name: string = user.name;
    signal active = user.active;
    signal message: string = greeting(input);

    return (
        <section>
            <h1>Owned async records and strings</h1>
            <p>Input: <span>{input}</span></p>
            <p>User ID: <span>{user.id}</span></p>
            <p>Name: <span>{name}</span></p>
            <p>Active: <span>{active}</span></p>
            <p>Greeting: <span>{message}</span></p>
            <button onClick={() => input++}>Next user</button>
            <button
                onClick={() => { input++; input++; }}
            >Next two users</button>
            <button onClick={() => input = -10}>Fail lookup</button>
            <button onClick={() => input = 17}>Reset user</button>
        </section>
    );
}
