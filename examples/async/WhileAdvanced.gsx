extern async fn load(id: i64) -> i64;
async fn App(id: i64) -> i64 {
    while false {}
    var outer = 0;
    var total = 0;
    var enabled = true;
    while enabled && outer < id {
        var inner = 0;
        while inner < 3 {
            inner += 1;
            if inner == 2 { continue; }
            if inner > 2 { break; }
        }
        let value = await load(id + outer);
        total += value;
        outer += 1;
        if outer >= id { enabled = false; }
    }
    return total;
}
