/* Native capability only. Password algorithms/encoding/verification are libsodium.
 * ABI declarations follow libsodium crypto_pwhash.h; no algorithm is copied here.
 * Standalone libuv loop for the package proof; HTTP reactor integration is B169.
 */
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>
#include <string.h>
#include <stdlib.h>
#include <dlfcn.h>
#include <uv.h>

typedef struct { unsigned char *data; int64_t len; } AuthBytes;
typedef void (*AuthWakeFn)(void *context);
typedef struct { uv_loop_t *loop; AuthWakeFn wake; void *context; uv_thread_t owner; int bound; } AuthBinding;
typedef int (*InitFn)(void);
typedef size_t (*SizeFn)(void);
typedef int (*AlgFn)(void);
typedef int (*HashFn)(char *, const char *, unsigned long long, unsigned long long, size_t, int);
typedef int (*VerifyFn)(const char *, const char *, unsigned long long);
typedef void (*ZeroFn)(void *, size_t);
typedef const char *(*VersionFn)(void);
static HashFn hash_password;
static VerifyFn verify_password;
static ZeroFn erase;
static AlgFn argon2id;
static VersionFn version;
static void *library;
static uv_loop_t loop;
static uv_loop_t *active_loop = &loop;
static int external_loop;
static AuthBinding binding;
extern int r_context_is_current(void *) __attribute__((weak));
extern void r_auth_wake(void) __attribute__((weak));
static uv_thread_t owner;
static int ready;
static int64_t next_id = 1;
static int64_t off_owner_completed;
static int64_t peak;

typedef struct {
    uv_work_t work;
    int64_t id;
    int operation, done, cancelled, ok, matched, off_owner;
    size_t length;
    AuthWakeFn wake;
    void *wake_context;
    unsigned char password[256];
    char encoded[128];
} PasswordJob;
static PasswordJob jobs[2];
static int bound_owner_current(void) {
    if (!binding.bound) return 1;
    uv_thread_t current = uv_thread_self();
    return uv_thread_equal(&binding.owner, &current) &&
        (!binding.context || !r_context_is_current || r_context_is_current(binding.context));
}

/* The package proof owns its loop by default. The HTTP reactor may attach its
 * already-running loop before the first provider is created; this avoids a
 * nested uv_run and lets r_next provide the only event-loop pump. */
int auth_password_bind_context(uv_loop_t *target, AuthWakeFn wake, void *context) {
    if (!target || (context && r_context_is_current && !r_context_is_current(context))) return 0;
    if (binding.bound && (binding.loop != target || binding.wake != wake || binding.context != context)) return 0;
    if (ready && !binding.bound) return 0;
    if (ready && active_loop != target) return 0;
    if (binding.bound && !bound_owner_current()) return 0;
    if (!binding.bound) {
        binding = (AuthBinding){ .loop = target, .wake = wake, .context = context,
            .owner = uv_thread_self(), .bound = 1 };
        active_loop = target; external_loop = 1;
    }
    return 1;
}
void auth_password_use_loop(uv_loop_t *target) {
    (void)auth_password_bind_context(target, NULL, NULL);
}
int32_t auth_password_ready(void) {
    if (ready) { uv_thread_t current = uv_thread_self(); return bound_owner_current() && uv_thread_equal(&owner, &current); }
    if (!bound_owner_current()) return 0;
    library = dlopen("libsodium.so.23", RTLD_NOW | RTLD_LOCAL);
    if (!library) return 0;
    InitFn init = (InitFn)dlsym(library, "sodium_init");
    SizeFn bytes = (SizeFn)dlsym(library, "crypto_pwhash_strbytes");
    hash_password = (HashFn)dlsym(library, "crypto_pwhash_str_alg");
    verify_password = (VerifyFn)dlsym(library, "crypto_pwhash_str_verify");
    argon2id = (AlgFn)dlsym(library, "crypto_pwhash_alg_argon2id13");
    erase = (ZeroFn)dlsym(library, "sodium_memzero");
    version = (VersionFn)dlsym(library, "sodium_version_string");
    if (!init || !bytes || !hash_password || !verify_password || !argon2id || !erase || !version ||
        bytes() != 128 || init() < 0) {
        dlclose(library); library = NULL; return 0;
    }
    if (!external_loop && uv_loop_init(&loop) != 0) {
        dlclose(library); library = NULL; return 0;
    }
    owner = uv_thread_self(); ready = 1; return 1;
}
static int on_owner(void) {
    if (!ready || !bound_owner_current()) return 0;
    uv_thread_t current = uv_thread_self(); return uv_thread_equal(&owner, &current);
}
static PasswordJob *find_job(int64_t id) {
    if (!on_owner() || id <= 0) return NULL;
    for (size_t i = 0; i < 2; ++i) if (jobs[i].id == id) return &jobs[i];
    return NULL;
}
int64_t auth_password_busy(void) {
    if (!on_owner()) return 0;
    int64_t count = 0; for (size_t i = 0; i < 2; ++i) if (jobs[i].id) ++count;
    return count;
}
static void password_work(uv_work_t *work) {
    PasswordJob *job = work->data;
    uv_thread_t current = uv_thread_self();
    job->off_owner = !uv_thread_equal(&owner, &current);
    if (!job->off_owner) { erase(job->password, sizeof job->password); return; }
    if (job->operation == 1) {
        /* Explicit Argon2id 1.3, two passes, 64 MiB; salts generated by libsodium. */
        job->ok = hash_password(job->encoded, (const char *)job->password,
            (unsigned long long)job->length, 2, (size_t)64 * 1024 * 1024, argon2id()) == 0;
    } else {
        job->matched = verify_password(job->encoded, (const char *)job->password,
            (unsigned long long)job->length) == 0;
        job->ok = 1;
    }
    erase(job->password, sizeof job->password);
}
static void password_done(uv_work_t *work, int status) {
    PasswordJob *job = work->data;
    if (status) job->ok = 0;
    if (job->off_owner) ++off_owner_completed;
    erase(job->password, sizeof job->password); job->done = 1;
    if (job->wake) job->wake(job->wake_context);
    else if (r_auth_wake) r_auth_wake();
}
int64_t auth_password_start(int32_t operation, AuthBytes password, AuthBytes encoded) {
    if (!auth_password_ready() || (operation != 1 && operation != 2) || !password.data ||
        password.len < 1 || password.len > 256 || next_id == INT64_MAX) return 0;
    if (operation == 2 && (!encoded.data || encoded.len != 128 ||
        !memchr(encoded.data, 0, 128) || encoded.data[127] != 0)) return 0;
    PasswordJob *job = NULL;
    for (size_t i = 0; i < 2; ++i) if (!jobs[i].id) { job = &jobs[i]; break; }
    if (!job) return 0;
    memset(job, 0, sizeof *job); job->id = next_id++; job->operation = operation;
    job->wake = binding.wake; job->wake_context = binding.context;
    job->length = (size_t)password.len; memcpy(job->password, password.data, job->length);
    if (operation == 2) memcpy(job->encoded, encoded.data, 128);
    job->work.data = job;
    if (uv_queue_work(active_loop, &job->work, password_work, password_done) != 0) {
        erase(job, sizeof *job); return 0;
    }
    const int64_t busy = auth_password_busy(); if (busy > peak) peak = busy;
    return job->id;
}
void auth_password_tick(int32_t wait) {
    if (on_owner() && !external_loop) uv_run(active_loop, wait ? UV_RUN_ONCE : UV_RUN_NOWAIT);
}
void auth_password_cancel(int64_t id) {
    PasswordJob *job = find_job(id); if (!job) return;
    job->cancelled = 1;
    if (!job->done) uv_cancel((uv_req_t *)&job->work);
}
/* 0 pending, 1 completed, 2 backend failure, 3 cancelled, -1 invalid handle. */
int32_t auth_password_take(int64_t id, unsigned char *encoded, bool *matched) {
    PasswordJob *job = find_job(id);
    if (!job || !encoded || !matched) return -1;
    if (!job->done) return 0;
    memset(encoded, 0, 128); *matched = false;
    const int result = job->cancelled ? 3 : job->ok ? 1 : 2;
    if (result == 1) { memcpy(encoded, job->encoded, 128); *matched = job->matched != 0; }
    erase(job, sizeof *job); return result;
}
int64_t auth_password_off_owner(void) { return on_owner() ? off_owner_completed : 0; }
int64_t auth_password_peak(void) { return on_owner() ? peak : 0; }
int64_t auth_password_version(unsigned char *output) {
    if (!output || !auth_password_ready()) return 0;
    const char *text = version(); size_t length = strlen(text); if (length > 63) return 0;
    memset(output, 0, 64); memcpy(output, text, length); return (int64_t)length;
}
int auth_password_release_context(uv_loop_t *target, void *context) {
    if (!binding.bound) return !ready && !jobs[0].id && !jobs[1].id;
    if (binding.loop != target || binding.context != context || !target || !bound_owner_current()) return 0;
    if (ready && (!on_owner() || auth_password_busy() != 0)) return 0;
    if (ready) {
        for (size_t i = 0; i < 2; ++i) {
            erase(jobs[i].password, sizeof jobs[i].password);
            memset(&jobs[i], 0, sizeof jobs[i]);
        }
        if (library) dlclose(library);
        library = NULL;
        hash_password = NULL; verify_password = NULL; erase = NULL;
        argon2id = NULL; version = NULL; ready = 0;
    }
    active_loop = &loop; external_loop = 0; memset(&binding, 0, sizeof binding);
    return 1;
}
