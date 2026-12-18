// String parameters are supported for defined async functions. Host adapters
// remain scalar (i64); this function is ordinary generated Goose code.
extern async fn fetchNumber(id: i64) -> i64;

async fn confirm(choice: string) -> string {
    let probe = fetchNumber(choice.len);
    return choice;
}
