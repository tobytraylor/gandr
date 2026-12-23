export async function app(id, fetchNumber, observe = () => {}) {
    const loadPerson = async key => {
        await fetchNumber(key);
        return key > 0
            ? {name: 'Bea π 🪿', visits: 2, active: true}
            : {name: 'Ada π 🪿', visits: 1, active: false};
    };
    let person = await loadPerson(id);
    const snapshot = person;
    person = await loadPerson(id + 1);
    observe(snapshot.name);
    observe(person.name);
    observe(snapshot.visits);
    observe(person.active);
    return person.name;
}
