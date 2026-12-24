extern async fn beforePersist(value: i64) -> i64;
extern fn persistProposal(label: string, accepted: i64) -> i64;

server action fn saveProposal(label: string, count: i64) -> i64 {
    let accepted = await beforePersist(count);
    return persistProposal(label, accepted);
}
