fn Layout(children: Children) {
    signal count = 0;
    return (
        <main>
            <Title>Layout default / Gandr</Title>
            <h1>Route layouts</h1>
            <p>Outer count: {count}</p>
            <button
                onClick={() => count++}
            >Increment outer layout</button>
            <nav>
                <a href="/demos/route-layouts">Index page</a>
                <a
                    href="/demos/route-layouts/details"
                >Nested page</a>
            </nav>
            {children}
        </main>
    );
}
