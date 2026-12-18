// Fragments emit sibling elements without introducing a wrapper node.
fn FragmentExample() {
    return <>
        <p>First sibling</p>
        <>
            <p>Nested sibling</p>
            <p>Another sibling</p>
        </>
    </>;
}

fn App() {
    signal count = 0;
    return <>
        <FragmentExample />
        <p>{count}</p>
        <button onClick={() => count += 1}>Increment</button>
    </>;
}
