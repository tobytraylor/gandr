struct User { name: string }

fn Card(user: User) {
    return (
        <article>
            <strong>{user.name}</strong>
        </article>
    );
}
