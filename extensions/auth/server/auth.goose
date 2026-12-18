// Native-only session foundation. Actual credential/provider verification is separate.
namespace auth;
import std;
import os;
import session_model from "../model";

const CAPACITY: i64 = 32;
const MAX_TTL:  i64 = 604800;
const MAX_TIME: i64 = 0x7fffffffffffffff;
struct Token { bytes: u8[32] = [0; 32] }
struct Entry {
    active:  bool                = false,
    token:   Token               = Token {},
    session: auth_model::Session = auth_model::Session {},
}
struct Store { entries: Entry[32] = [Entry {}; 32] }
struct Ticket { token: Token = Token {}, session: auth_model::Session = auth_model::Session {} }
enum Created { Success { ticket: Ticket }, InvalidIdentity, InvalidLifetime, Full, EntropyUnavailable }

// Full fixed-width comparison; this is not a claim of an audited constant-time ABI.
fn same_token(a: const Token&, b: const Token&) -> bool {
    var difference: u8 = 0;
    for i in 32 { difference |= a.bytes[i] ^ b.bytes[i]; }
    return difference == 0;
}
fn nonzero(token: const Token&) -> bool {
    var value: u8 = 0; for byte in token.bytes { value |= byte; } return value != 0;
}
fn create_session(store: Store&, user: auth_model::User, now: i64, lifetime: i64) -> Created {
    if user.id <= 0 { return Created.InvalidIdentity; }
    if now < 0 || lifetime <= 0 || lifetime > MAX_TTL || now > MAX_TIME - lifetime { return Created.InvalidLifetime; }
    var slot: i64 = -1;
    for entry, i in store.entries {
        if entry.active && now >= entry.session.expires_at { store.entries[i] = Entry {}; }
        if !store.entries[i].active && slot < 0 { slot = i; }
    }
    if slot < 0 { return Created.Full; }
    for attempt in 3 {
        var token = Token {};
        if !random_bytes(token.bytes) { return Created.EntropyUnavailable; }
        var collision = !nonzero(token);
        for entry in store.entries { if entry.active && same_token(entry.token, token) { collision = true; } }
        if collision { continue; }
        let session = auth_model::Session { user: user, created_at: now, expires_at: now + lifetime };
        store.entries[slot] = Entry { active: true, token: token, session: session };
        return Created.Success { ticket: Ticket { token: token, session: session } };
    }
    return Created.EntropyUnavailable;
}
fn get_session(store: const Store&, token: const Token&, now: i64) -> auth_model::Current {
    if now < 0 || !nonzero(token) { return auth_model::Current.SignedOut; }
    for entry in store.entries {
        if entry.active && same_token(entry.token, token) && now >= entry.session.created_at && now < entry.session.expires_at {
            return auth_model::Current.SignedIn { session: entry.session };
        }
    }
    return auth_model::Current.SignedOut;
}
fn sign_out(store: Store&, token: const Token&) -> bool {
    for entry, i in store.entries {
        if entry.active && same_token(entry.token, token) { store.entries[i] = Entry {}; return true; }
    }
    return false;
}
fn token_hex(token: const Token&) -> u8[>..] {
    let alphabet = "0123456789abcdef"; var text: u8[>..] = [];
    for byte in token.bytes { text.push(alphabet[(byte >> 4) as i64]); text.push(alphabet[(byte & 15) as i64]); }
    return text;
}
fn nibble(c: u8) -> i64 {
    if c >= '0' && c <= '9' { return c - '0'; }
    if c >= 'a' && c <= 'f' { return c - 'a' + 10; }
    return -1;
}
enum Parsed { Valid { token: Token }, Invalid }
fn parse_token(text: const u8[:]) -> Parsed {
    if text.len != 64 { return Parsed.Invalid; } var token = Token {};
    for i in 32 {
        let high = nibble(text[i * 2]); let low = nibble(text[i * 2 + 1]);
        if high < 0 || low < 0 { return Parsed.Invalid; } token.bytes[i] = (high * 16 + low) as u8;
    }
    if !nonzero(token) { return Parsed.Invalid; }
    return Parsed.Valid { token: token };
}
