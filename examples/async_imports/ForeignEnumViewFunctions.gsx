import enum_record_bridge from "./enum_record_bridge";

extern async fn fetchNumber(id: i64) -> i64;

async fn loadProfile(id: i64) -> enum_record_bridge::Wrapper {
    let first = await fetchNumber(id);
    let flat = enum_record_bridge::makeProfile(first);
    if id == 1 {
        return enum_record_bridge::bumpWrapped(
            enum_record_bridge::wrap(flat),
            1
        );
    }
    return enum_record_bridge::wrap(flat);
}
