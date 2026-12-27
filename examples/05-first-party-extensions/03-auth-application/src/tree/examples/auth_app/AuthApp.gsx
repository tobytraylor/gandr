// Input signals and a safe session projection; the server owns authority.
fn AuthApp() {
    signal email = "ada@example.test";
    signal password = "";
    signal user = 0;
    signal registered = 0;
    signal protected = 0;

    return (
        <main>
            <h1>Authenticated request</h1>
            <p>{
                user > 0 ? "The server session is active.": "Sign in to load protected data."
            }
            </p>
            <form onSubmit={() => user = signIn(email, password)}>
                <label>Email<input
                        type="email"
                        value={email}
                        required={true}
                        onInput={(event) => email = event.currentTarget.value}
                    />
                </label>
                <label>Password<input
                        type="password"
                        value={password}
                        required={true}
                        onInput={
                            (event) => password = event.currentTarget.value
                        }
                    />
                </label>
                <button
                    type="submit"
                    disabled={
                        isPending(user) || isPending(registered) || isPending(
                            protected
                        )
                    }
                >Sign in</button>
                <button
                    type="button"
                    onClick={() => registered = register(email, password)}
                    disabled={isPending(user) || isPending(registered)}
                >Create local account</button>
            </form>
            <p>Public user id: <strong>{user}</strong></p>
            <p>{
                registered == -2 ? "Local account created. You can sign in.": ""
            }
            </p>
            <p>Protected result: <strong>{user > 0 ? protected: 0}</strong></p>
            <button
                onClick={() => protected = loadProtected()}
                disabled={
                    user <= 0 || isPending(user) || isPending(protected)
                        || isPending(registered)
                }
            >Load protected data</button>
            <button
                onClick={() => user = signOut()}
                disabled={
                    user <= 0 || isPending(user) || isPending(protected)
                        || isPending(registered)
                }
            >Sign out</button>
        </main>
    );
}
