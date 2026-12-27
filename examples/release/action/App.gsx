fn App() {
    signal draft = 1;
    signal proposal = 0;
    signal confirmed = 0;
    return (
        <main>
            <p>Draft: {draft}</p>
            <p>Confirmed: {confirmed}</p>
            <button onClick={() => draft++}>Edit</button>
            <form onSubmit={
                () => { proposal = draft; confirmed = saveCount(draft); }
            }>
                <button type="submit">Save</button>
            </form>
            <p>Proposal: {proposal}</p>
        </main>
    );
}
