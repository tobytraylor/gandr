import.shared.card;
import math from "helpers";

fn App() {
    let user = User { name: "Ada" };
    return (
        <main>
            <Card user={user} />
            <p>{math::double(21)}</p>
        </main>
    );
}
