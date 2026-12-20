fn Layout(children: Children) {
    signal count = 100;
    return (
        <section>
            <h2>Nested layout</h2>
            <p>Nested count: {count}</p>
            <button
                onClick={() => count++}
            >Increment nested layout</button>
            {children}
        </section>
    );
}
