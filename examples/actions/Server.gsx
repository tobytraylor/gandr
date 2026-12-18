// Public action declaration; the native capability stays in Backend.goose.
extern fn persistPreferences(name: string, plan: string, contact: string) -> i64;

server action fn savePreferences(name: string, plan: string, contact: string) -> i64 {
    return persistPreferences(name, plan, contact);
}
