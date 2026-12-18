// One schedule shared by the rendered labels and the native HTTP timer adapter.
extern async fn fetchItem(key: i64) -> i64;

fn itemDelay(id: i64) -> i64 {
    return id == 1 ? 2000: id == 2 ? 4000: id == 3 ? 500: 1000;
}

async fn loadItem(id: i64, run: i64, group: i64) -> i64 {
    return fetchItem((run * 10 + id) * 10 + group);
}
