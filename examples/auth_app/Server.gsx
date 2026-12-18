// The native HTTP adapter intercepts these action operations. The extern
// functions are private code-generation stubs and are never trusted for auth.
extern fn authSignIn(email: string, password: string) -> i64;
extern fn authRegister(email: string, password: string) -> i64;
extern fn authSignOut() -> i64;

server action fn signIn(email: string, password: string) -> i64 {
    return authSignIn(email, password);
}

server action fn register(email: string, password: string) -> i64 {
    return authRegister(email, password);
}

server action fn loadProtected(context: RequestContext) -> i64 {
    if context.authenticated { return context.user_id; }
    return 0;
}

server action fn signOut() -> i64 {
    return authSignOut();
}
