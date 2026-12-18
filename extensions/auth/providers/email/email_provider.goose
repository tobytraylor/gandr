// Native email/password provider. The C capability owns only hashing work.
namespace auth_email;
import std;
import os;
import auth from "../../server";
import session_model from "../../model";
import async_tasks from "../../../../packages/runtime/tasks";
namespace q = async_tasks;

enum Status { Registered, SignedIn, Rejected, InvalidInput, AccountUnavailable, Unavailable }
struct Result {
    status: Status           = Status.Unavailable,
    user:   auth_model::User = auth_model::User {},
    ticket: auth::Ticket     = auth::Ticket {},
}
struct Email { bytes: u8[128] = [0; 128], len: i64 = 0 }
struct Account {
    ready: bool             = false, email: Email = Email {},
    user:  auth_model::User = auth_model::User {}, hash: u8[128] = [0; 128],
}
struct Provider {
    scope:     q::Scope, results: q::Store<Result>,
    accounts:  Account[32] = [Account {}; 32], sessions: auth::Store = auth::Store {},
    next_user: i64         = 1, available: bool = false, closed: bool = false,
    native:    i64         = 0, task: q::Token = q::Token {},
    operation: i32         = 0, account: i64 = -1, email: Email = Email {},
    issued_at: i64         = 0, lifetime: i64 = 0, cancel_sent: bool = false,
}
extern fn auth_password_ready() -> i32;
extern fn auth_password_start(operation: i32, password: const u8[:], encoded: const u8[:]) -> i64;
extern fn auth_password_tick(wait: i32);
extern fn auth_password_cancel(id: i64);
extern fn auth_password_take(id: i64, encoded: u8[128]&, matched: bool&) -> i32;
extern fn auth_password_busy() -> i64;
extern fn auth_password_off_owner() -> i64;
extern fn auth_password_peak() -> i64;
extern fn auth_password_version(out: u8[64]&) -> i64;

fn monotonic_ms() -> i64 { return clock_ns() / 1000000; }
fn create() -> Provider {
    var scope = q::scope(); assert(q::advance(scope, monotonic_ms()));
    let results = q::store(scope, Result {});
    return Provider { scope: scope, results: results, available: auth_password_ready() == 1 };
}
fn email_address(text: const u8[:]) -> Email, bool {
    var email = Email {}; if text.len < 3 || text.len > 128 { return email, false; }
    var at: i64 = -1; var dot = false;
    for c, i in text {
        if c == '@' { if at >= 0 || i == 0 || i == text.len - 1 { return Email {}, false; } at = i; }
        else if !((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
            (c >= '0' && c <= '9') || c == '.' || c == '_' || c == '+' || c == '-') { return Email {}, false; }
        if at >= 0 && i > at + 1 && i < text.len - 1 && c == '.' { dot = true; }
        email.bytes[i] = if c >= 'A' && c <= 'Z' { c + 32 } else { c };
    }
    email.len = text.len; return email, at > 0 && dot;
}
fn password_valid(password: const u8[:]) -> bool {
    if password.len > 256 { return false; }
    var count: i64 = 0; var canonical: u8[>..] = [];
    each_utf8(password) { cp => count++; push_utf8(canonical, cp); }
    return count >= 15 && canonical == password;
}
fn find_account(p: const Provider&, email: const Email&) -> i64 {
    for account, i in p.accounts {
        if account.ready && account.email.bytes[..account.email.len] == email.bytes[..email.len] { return i; }
    }
    return -1;
}
fn immediate(p: Provider&, value: Result) -> q::Task<Result> {
    let task = q::deferred(p.scope, p.results);
    if task.admission.kind == 0 { assert(q::resolve(p.scope, p.results, task.ticket, value)); }
    return task;
}
fn retire_job(p: Provider&) {
    p.native = 0; p.task = q::Token {}; p.operation = 0; p.account = -1;
    p.email = Email {}; p.issued_at = 0; p.lifetime = 0; p.cancel_sent = false;
}
fn service(p: Provider&, wait: bool = false) {
    if p.scope.active { assert(q::advance(p.scope, monotonic_ms())); }
    loop {
        let work, ok = q::take_work(p.scope); if !ok { break; }
        if p.native != 0 && (work.kind == q::CANCEL_SCOPE ||
            (work.kind == q::CANCEL && q::same(work.ticket, p.task))) {
            auth_password_cancel(p.native); p.cancel_sent = true;
        }
    }
    if p.native == 0 { return; }
    if !q::accepts(p.scope, p.task) && !p.cancel_sent { auth_password_cancel(p.native); p.cancel_sent = true; }
    auth_password_tick(if wait { 1 } else { 0 });
    if p.scope.active { assert(q::advance(p.scope, monotonic_ms())); }
    var encoded: u8[128] = [0; 128]; var matched = false;
    let status = auth_password_take(p.native, encoded, matched); if status == 0 { return; }
    if q::accepts(p.scope, p.task) {
        if status != 1 { q::reject(p.scope, p.task, q::Error { kind: q::TRANSPORT }); }
        else if p.operation == 1 {
            let user = auth_model::User { id: p.next_user }; p.next_user++;
            p.accounts[p.account] = Account { ready: true, email: p.email, user: user, hash: encoded };
            assert(q::resolve(p.scope, p.results, p.task, Result { status: Status.Registered, user: user }));
        } else if p.account >= 0 && matched {
            let user = p.accounts[p.account].user;
            let created = auth::create_session(p.sessions, user, p.issued_at, p.lifetime);
            match created {
                Success value => {
                    let result = Result { status: Status.SignedIn, user: user, ticket: value.ticket };
                    if !q::resolve(p.scope, p.results, p.task, result) { auth::sign_out(p.sessions, value.ticket.token); }
                },
                _ => { q::resolve(p.scope, p.results, p.task, Result {}); },
            }
        } else { assert(q::resolve(p.scope, p.results, p.task, Result { status: Status.Rejected })); }
    }
    retire_job(p);
}
fn begin(p: Provider&, operation: i32, email: const u8[:], password: const u8[:], now: i64, lifetime: i64) -> q::Task<Result> {
    service(p);
    if p.closed { return q::Task<Result> { admission: q::Error { kind: q::DISPOSED } }; }
    if !p.available { return immediate(p, Result {}); }
    if p.native != 0 { return q::Task<Result> { admission: q::Error { kind: q::CAPACITY } }; }
    let address, valid = email_address(email);
    if !valid || !password_valid(password) || (operation == 2 &&
        (now < 0 || lifetime < 1 || lifetime > auth::MAX_TTL || now > auth::MAX_TIME - lifetime)) {
        return immediate(p, Result { status: if operation == 2 { Status.Rejected } else { Status.InvalidInput } });
    }
    let known = find_account(p, address); var index = known;
    if operation == 1 {
        if known >= 0 { return immediate(p, Result { status: Status.AccountUnavailable }); }
        index = -1; for account, i in p.accounts { if !account.ready && index < 0 { index = i; } }
        if index < 0 || p.next_user == auth::MAX_TIME { return immediate(p, Result { status: Status.Unavailable }); }
    }
    let task = q::start(p.scope, p.results, q::request(operation, ""), 10000);
    if task.admission.kind != 0 { return task; }
    let work, ok = q::take_work(p.scope); assert(ok && work.kind == q::START && q::same(work.ticket, task.ticket));
    p.operation = operation; p.account = index; p.email = address; p.task = task.ticket;
    p.issued_at = now; p.lifetime = lifetime;
    // Unknown users do full same-policy hashing work, but can never get a session.
    let native_operation: i32 = if operation == 1 || known < 0 { 1 } else { 2 };
    let hash = if known >= 0 { p.accounts[known].hash } else { [0 as u8; 128] };
    p.native = auth_password_start(native_operation, password, hash);
    if p.native == 0 { q::reject(p.scope, task.ticket, q::Error { kind: q::CAPACITY }); retire_job(p); }
    return task;
}
fn sign_up_email(p: Provider&, email: const u8[:], password: const u8[:]) -> q::Task<Result> {
    return begin(p, 1, email, password, 0, 0);
}
fn sign_in_email(p: Provider&, email: const u8[:], password: const u8[:], now: i64, lifetime: i64 = 3600) -> q::Task<Result> {
    return begin(p, 2, email, password, now, lifetime);
}
fn read(p: const Provider&, task: q::Task<Result>) -> q::Outcome<Result> { return q::read(p.scope, p.results, task); }
// CLI convenience only: production integration must service its actual reactor loop.
fn finish(p: Provider&, task: q::Task<Result>) -> q::Outcome<Result> {
    loop { service(p); let result = read(p, task); if result.status != q::PENDING {
        // A cancelled task may still own native password buffers until the worker drains.
        while p.native != 0 && q::same(p.task, task.ticket) { service(p, true); }
        if task.admission.kind == 0 { q::release(p.scope, p.results, task); }
        return result;
    } service(p, true); }
}
fn cancel(p: Provider&, task: q::Task<Result>) -> bool { let ok = q::cancel(p.scope, task); service(p); return ok; }
fn close(p: Provider&) {
    if !p.closed { p.closed = true; q::dispose(p.scope); }
    while p.native != 0 { service(p, true); }
    p.accounts = [Account {}; 32]; p.sessions = auth::Store {};
}
fn get_session(p: const Provider&, token: const auth::Token&, now: i64) -> auth_model::Current {
    if p.closed { return auth_model::Current.SignedOut; } return auth::get_session(p.sessions, token, now);
}
fn sign_out(p: Provider&, token: const auth::Token&) -> bool { return !p.closed && auth::sign_out(p.sessions, token); }
