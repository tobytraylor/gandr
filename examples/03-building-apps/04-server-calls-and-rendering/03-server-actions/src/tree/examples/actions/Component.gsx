// One explicit server action owns this form submission. Reads and edits stay local.
fn ActionPreferences() {
    signal name = "Toby";
    signal plan = "pro";
    signal contact = "email";
    signal response = 0;
    return (
        <main>
            <h1>Server action preferences</h1>
            <form
                onSubmit={() => response = savePreferences(name, plan, contact)}
            >
                <fieldset disabled={isPending(response)}>
                    <label>Name<input
                            type="text"
                            name="name"
                            required={true}
                            value={name}
                            onInput={
                                (event) => name = event.currentTarget.value
                            }
                        />
                    </label>
                    <label>Plan<select
                            name="plan"
                            value={plan}
                            onChange={
                                (event) => plan = event.currentTarget.value
                            }
                        >
                            <option value="basic">Basic</option>
                            <option value="pro">Pro</option>
                        </select>
                    </label>
                    <fieldset>
                        <legend>Contact</legend>
                        <label><input
                                type="radio"
                                name="contact"
                                value="email"
                                checked={contact == "email"}
                                onChange={
                                    (event) => contact = event.currentTarget.value
                                }
                            />Email</label>
                        <label><input
                                type="radio"
                                name="contact"
                                value="sms"
                                checked={contact == "sms"}
                                onChange={
                                    (event) => contact = event.currentTarget.value
                                }
                            />SMS</label>
                    </fieldset>
                    <button type="submit">Save on server</button>
                </fieldset>
            </form>
            <p>{isPending(response) ? "Saving…": "Ready"}</p>
            <p>Last confirmed revision: {response}</p>
        </main>
    );
}
