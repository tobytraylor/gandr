fn FormsDemo() {
    signal name = "Toby";
    signal plan = "pro";
    signal contact = "email";
    signal savedName = "";
    signal savedPlan = "";
    signal savedContact = "";
    signal submissions = 0;
    return (
        <main>
            <h1>Preferences</h1>
            <form
                onSubmit={
                    () => {
                        savedName = name;
                        savedPlan = plan;
                        savedContact = contact;
                        submissions++;
                    }
                }
            >
                <label>Name<input
                        type="text"
                        name="name"
                        required={true}
                        value={name}
                        onInput={(event) => name = event.currentTarget.value}
                    />
                </label>
                <label>Plan<select
                        name="plan"
                        value={plan}
                        onChange={(event) => plan = event.currentTarget.value}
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
                <button type="submit">Save preferences</button>
                <button
                    type="button"
                    onClick={
                        () => {
                            name = "Goose";
                            plan = "basic";
                            contact = "sms";
                        }
                    }
                >Use defaults</button>
            </form>
            <p>Submissions: {submissions}</p>
            <p>Saved name: {savedName}</p>
            <p>Saved plan: {savedPlan}</p>
            <p>Saved contact: {savedContact}</p>
        </main>
    );
}
