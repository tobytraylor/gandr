# Authenticated async reads

Sign in at /auth-app, then open /auth-reads. The same authored server reads run
in process during request-owned SSR and through generated typed POSTs on browser
refresh. The direct and wrapped reads deliberately suspend on a controlled local
HTTP capability. Context is a native-only first parameter; callers omit it.
The shared wrapper and public server wrapper retain the request context.

Anonymous reads return zero. This example exposes only safe public integers,
not cookie tickets, account records or credentials. SSR replies are no-store;
completed state resumes without refetch. Existing owner cancellation applies.
The example does not synchronize identities across tabs: reload after signin or
signout. No general permission policy, production auth or streaming SSR is claimed.
