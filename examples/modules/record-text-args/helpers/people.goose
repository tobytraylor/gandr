namespace people;

struct Person { title: u8[..6], active: bool, visits: i64 }

fn profile() -> Person {
    var title: u8[..6] = [];
    title.append("ok");
    return Person { title: title, active: true, visits: 1 };
}

fn summarize(value: Person) -> i64 {
    return value.title.len + value.visits;
}
