extern async fn fetchNumber(id: i64) -> i64;

struct Person { name: string, visits: i64, active: bool }

async fn loadPerson(id: i64) -> Person {
    await fetchNumber(id);
    if id > 0 { return Person { name: "Bea π 🪿", visits: 2, active: true }; }
    return Person { name: "Ada π 🪿", visits: 1, active: false };
}

async fn App(id: i64) -> string {
    var person = await loadPerson(id);
    let snapshot = person;
    person = await loadPerson(id + 1);
    print(snapshot.name);
    print(person.name);
    print(snapshot.visits);
    print(person.active);
    return person.name;
}

async fn capacityRecords(id: i64) -> i64 {
    var person = await loadPerson(id);
    for i in 40 { person = await loadPerson(id + i + 1); }
    return person.visits;
}
