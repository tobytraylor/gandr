extern async fn queryRow(id: i64) -> Row;
server async fn loadRow(id: i64) -> Row { return queryRow(id); }
