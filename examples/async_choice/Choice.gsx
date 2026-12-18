// A controlled select drives a string-valued async signal through the value
// change event ABI.
fn App() {
    signal choice: string = "basic";
    signal message: string = confirm(choice);
    return (
        <main>
            <label>
                Plan
                <select
                    value={choice}
                    onChange={(event) => choice = event.currentTarget.value}
                >
                    <option value="basic">Basic</option>
                    <option value="pro">Pro</option>
                </select>
            </label>
            <p>{message}</p>
            <fieldset>
                <legend>Plan (radio)</legend>
                <label><input
                        type="radio"
                        name="plan"
                        value="basic"
                        checked={choice == "basic"}
                        onChange={(event) => choice = event.currentTarget.value}
                    />Basic</label>
                <label><input
                        type="radio"
                        name="plan"
                        value="pro"
                        checked={choice == "pro"}
                        onChange={(event) => choice = event.currentTarget.value}
                    />Pro</label>
            </fieldset>
        </main>
    );
}
