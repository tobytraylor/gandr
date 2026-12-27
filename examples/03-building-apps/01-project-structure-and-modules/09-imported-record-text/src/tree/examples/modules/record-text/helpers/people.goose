namespace people;
import std;

struct Person { title: u8[..16], active: bool, visits: i64 }

fn profile(seed: i64) -> Person {
    var title: u8[..16] = [];
    if seed == 0 { title.append("Gandr"); } else { format(title, "Ada", seed); }
    return Person { title: title, active: true, visits: seed + 2 };
}
