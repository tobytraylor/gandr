extern async fn fetchNumber(id: i64) -> i64;

async fn childName(id: i64) -> string {
    await fetchNumber(id);
    if id > 0 { return "新しい値"; }
    return "古い値";
}

async fn App(id: i64) -> string {
    var title = "最初の値";
    title = await childName(id);
    let snapshot = title;
    title = await childName(id + 1);
    print(snapshot);
    print(title);
    return title;
}

async fn capacityText(id: i64) -> string {
    var text = "";
    for i in 70 { text = "0123456789"; }
    return text;
}
