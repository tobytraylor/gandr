// One bounded action lane: the draft remains local while the confirmed value
// changes only after the server action settles.
fn App() {
    signal draft = 1;
    signal proposal = 0;
    signal confirmed = 0;
    signal attempted = false;

    return (
        <main>
            <p>Draft: {draft}</p>
            <p>Displayed: {isPending(confirmed) ? proposal: confirmed}</p>
            <p>Attempted: {attempted}</p>
            <button onClick={() => draft++}>Edit draft</button>
            <form onSubmit={
                () => {
                    proposal = draft;
                    attempted = true;
                    confirmed = saveCount(draft);
                }
            }>
                <button type="submit">Save proposal</button>
            </form>
        </main>
    );
}
