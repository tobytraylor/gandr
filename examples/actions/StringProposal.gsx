// B014 bounded string prefix: the submitted proposal is copied before the
// asynchronous action settles, while later draft edits remain local.
fn App() {
    signal draft = "draft π";
    signal proposal = "";
    signal counter = 1;
    signal confirmed = 0;
    signal attempted = false;
    return (
        <main>
            <p>Draft: {draft}</p>
            <p>Proposal: {proposal}</p>
            <p>Counter: {counter}</p>
            <p>Confirmed: {confirmed}</p>
            <p>Attempted: {attempted}</p>
            <input
                type="text"
                value={draft}
                onInput={(event) => draft = event.currentTarget.value}
            />
            <button onClick={() => { draft = "newer 🪿"; }}>Edit draft</button>
            <form onSubmit={
                () => {
                    proposal = draft;
                    draft = "queued 🪿";
                    counter++;
                    attempted = true;
                    confirmed = saveProposal(draft, counter);
                }
            }>
                <button type="submit">Save proposal</button>
            </form>
        </main>
    );
}
