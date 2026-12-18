#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <errno.h>
#include <signal.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

/* Goose slices are passed by value as {data,len}; keep this declaration local
 * so this sidecar does not depend on private generated headers. */
typedef struct { unsigned char *data; long long len; } gandr_slice;

static pid_t gandr_children[4];
static int gandr_cleanup_installed;

static void gandr_cleanup_signal(int signal_number) {
    for (int i = 0; i < 4; ++i) {
        if (gandr_children[i] > 0) kill(-gandr_children[i], SIGTERM);
    }
    _exit(128 + signal_number);
}

static void gandr_cleanup_exit(void) {
    for (int i = 0; i < 4; ++i) {
        if (gandr_children[i] > 0) {
            kill(-gandr_children[i], SIGTERM);
            waitpid(gandr_children[i], NULL, 0);
            gandr_children[i] = 0;
        }
    }
}

static void gandr_install_cleanup(void) {
    if (gandr_cleanup_installed) return;
    gandr_cleanup_installed = 1;
    signal(SIGINT, gandr_cleanup_signal);
    signal(SIGTERM, gandr_cleanup_signal);
    atexit(gandr_cleanup_exit);
}

/* Small native capability used only by the bounded Goose consumer builder. */
int gandr_exec(gandr_slice command, long long length) {
    if (length < 0 || length > command.len) return 125;
    char *copy = (char *)malloc((size_t)length + 1);
    if (!copy) return 125;
    for (long long i = 0; i < length; ++i) copy[i] = (char)command.data[i];
    copy[length] = 0;
    int result = system(copy);
    free(copy);
    return result;
}

/* lstat deliberately does not follow a link. Missing paths are safe here:
 * the Goose caller checks the paths again after creating the owned tree. */
int gandr_is_symlink(gandr_slice path, long long length) {
    if (length < 0 || length > path.len) return 0;
    char *copy = (char *)malloc((size_t)length + 1);
    if (!copy) return 0;
    for (long long i = 0; i < length; ++i) copy[i] = (char)path.data[i];
    copy[length] = 0;
    struct stat info;
    int result = lstat(copy, &info) == 0 && S_ISLNK(info.st_mode);
    free(copy);
    return result;
}

/* Fill a caller-owned Goose buffer with a process-unique temporary directory
 * for one validation transaction. The path is deliberately constrained to
 * the /tmp/gandr-check-* namespace before Goose places it in a shell trap. */
long long gandr_temp_dir(gandr_slice result) {
    if (!result.data || result.len < 2) return 0;
    static char pattern[] = "/tmp/gandr-check-XXXXXX";
    strcpy(pattern, "/tmp/gandr-check-XXXXXX");
    char *path = mkdtemp(pattern);
    if (!path) return 0;
    size_t length = strlen(path);
    if (length >= (size_t)result.len) return 0;
    memcpy(result.data, path, length);
    result.data[length] = 0;
    return (long long)length;
}

/* Internal preview coordinator primitives. Children are process-group leaders
 * so a failed build or server restart cannot leave compiler descendants. */
long long gandr_process_spawn(gandr_slice command, long long length) {
    if (length < 0 || length > command.len) return -1;
    char *copy = (char *)malloc((size_t)length + 1);
    if (!copy) return -1;
    for (long long i = 0; i < length; ++i) copy[i] = (char)command.data[i];
    copy[length] = 0;
    pid_t child = fork();
    if (child == 0) {
        setpgid(0, 0);
        execl("/bin/sh", "sh", "-c", copy, (char *)0);
        _exit(127);
    }
    free(copy);
    if (child < 0) return -1;
    setpgid(child, child);
    gandr_install_cleanup();
    int slot = -1;
    for (int i = 0; i < 4; ++i) if (gandr_children[i] == 0) { slot = i; break; }
    if (slot < 0) { kill(-child, SIGTERM); waitpid(child, NULL, 0); return -1; }
    gandr_children[slot] = child;
    return (long long)child;
}

/* 0 means running, 1xxx is a normal exit, 2xxx is a signal, -1 is invalid. */
int gandr_process_poll(long long process) {
    int active = 0;
    for (int i = 0; i < 4; ++i) if (gandr_children[i] == (pid_t)process) { active = 1; break; }
    if (!active) return -1;
    int status = 0;
    pid_t result = waitpid((pid_t)process, &status, WNOHANG);
    if (result == 0) return 0;
    if (result < 0) return -1;
    for (int i = 0; i < 4; ++i) if (gandr_children[i] == (pid_t)process) gandr_children[i] = 0;
    if (WIFEXITED(status)) return 1000 + WEXITSTATUS(status);
    if (WIFSIGNALED(status)) return 2000 + WTERMSIG(status);
    return 2999;
}

int gandr_process_stop(long long process) {
    if (process <= 0) return -1;
    int active = 0;
    for (int i = 0; i < 4; ++i) if (gandr_children[i] == (pid_t)process) { active = 1; break; }
    if (!active) return -1;
    if (kill(-(pid_t)process, SIGTERM) != 0 && errno != ESRCH) return -1;
    int status = 0;
    while (waitpid((pid_t)process, &status, 0) < 0 && errno == EINTR) {}
    for (int i = 0; i < 4; ++i) if (gandr_children[i] == (pid_t)process) gandr_children[i] = 0;
    return 0;
}

void gandr_process_sleep(long long milliseconds) {
    if (milliseconds < 0) return;
    struct timespec delay = { milliseconds / 1000, (milliseconds % 1000) * 1000000L };
    while (nanosleep(&delay, &delay) < 0 && errno == EINTR) {}
}

/* Monotonic diagnostics only; enabled by the Goose build driver's opt-in trace. */
long long gandr_clock_us(void) {
    struct timespec now;
    if (clock_gettime(CLOCK_MONOTONIC, &now) != 0) return 0;
    return (long long)now.tv_sec * 1000000LL + now.tv_nsec / 1000;
}
