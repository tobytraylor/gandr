---
title: "Authentication foundations / Extensions / Gandr"
description: "The native Gandr session package and its remaining provider and HTTP integration work."
eyebrow: "EXTENSIONS / AUTH"
---

# Authentication foundations

Optional extension · use this package, another library, or your own implementation.

Native sessions, local credential verification and a working authenticated application.

## Working session prototype

**Experimental native package · extensions/auth/**

A bounded caller-owned store creates opaque sessions using OS-backed secure randomness, reads typed public session data, checks expiry and revokes a session on sign-out.

The public model excludes bearer tokens. A separate native/Wasm check exercises that public model; the session store itself remains native server code.

[Read the actual model, server source and verified output →](../../../extensions/auth/examples/Sessions.goose)

## Native email and password

The separate provider enrolls an ephemeral local account and verifies its password with maintained libsodium Argon2id APIs. Goose owns the account and task logic; a small libuv capability copies native inputs and bounds hashing to two jobs.

Only successful, still-owned verification creates a session. Cancelled/disposed late work cannot publish an account or session. This standalone worker proof is not connected to the HTTP reactor.

[Read the real credential-flow source and output →](../../../extensions/auth/examples/email/EmailPassword.goose)

## Working authenticated application

The local GSX/Wasm example enrolls an account, signs in, loads protected server data and signs out. Password work runs off the event loop; server-side cookie lookup authorizes the protected operation.

Public session state resumes from personalized no-store SSR. Private tickets stay in HttpOnly cookies. This is an explicit loopback development profile with process-memory accounts.

[Read the source or run the application →](../../../examples/auth_app/AuthApp.gsx)

## Identity verification comes first

The sessions-only example starts from a simulated trusted identity. The password provider verifies local stored credentials; it does not verify email inbox ownership. This package does not supply OAuth/OIDC or passkey providers.

The local application has its own bounded login and cookie transport with strict origin checks. Existing unrelated server functions are not automatically authenticated by this adapter. Client session data is a view; server-side checks must remain authoritative.

## What remains

General compiler-propagated request context and authenticated server-function declarations remain open beyond this explicit local adapter. Other providers and fuller account lifecycle remain separate work. Durable storage, concurrency, account lifecycle, authorization policy and production review are separate follow-ups.

[Provider lifecycle →](../../design/release-plan.md) · [Application integration →](../../design/release-plan.md) · [Storage and release readiness →](../../design/release-plan.md)

## Influence

[Better Auth](https://better-auth.com/docs/introduction) guides the typed user/session and adapter model. This package is an independent Goose implementation with no Better Auth service, TypeScript runtime or React dependency.

[Read the auth foundation guide →](guide.md)
