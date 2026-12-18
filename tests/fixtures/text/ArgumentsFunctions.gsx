async fn twin(query: string) -> i64 {
    let a = score(query);
    let b = score(query);
    return a + b;
}
