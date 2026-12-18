// Code-generation stubs only. The HTTP adapter owns the real provider and
// session lookup; these values are never accepted as authentication proof.
namespace auth_app_support;
import auth_http;
fn authSignIn(email: const u8[:], password: const u8[:]) -> i64 { abort("auth HTTP adapter was bypassed"); }
fn authRegister(email: const u8[:], password: const u8[:]) -> i64 { abort("auth HTTP adapter was bypassed"); }
fn context_user_id(id: i64) -> i64 { return auth_http::user_id(id); }
fn context_authenticated(id: i64) -> bool { return context_user_id(id) > 0; }
fn context_valid(id: i64, port: i32) -> bool { return auth_http::context_valid(id, port); }
fn authSignOut() -> i64 { abort("auth HTTP adapter was bypassed"); }
