struct User { id: i64, active: bool }

fn App() {
    signal users = [User { id: 12, active: true }];
    signal selectedIndex = 9;
    signal showSelection = false;
    signal visibleId = showSelection ? users[selectedIndex].id: 0;
    signal visibleActive = showSelection && users[selectedIndex].active;

    return (
        <main>
            <p>{showSelection ? "Selected": "Hidden"}: {visibleId}</p>
            <p>{visibleActive}</p>
            <button onClick={() => showSelection = true}>Show selection</button>
            <button onClick={() => selectedIndex = 0}>Select first user</button>
            <button onClick={() => showSelection = false}>Hide selection</button>
        </main>
    );
}
