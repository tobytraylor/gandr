/* B328 native capabilities. Request parsing, cache policy and compilation are
 * Goose-owned. No compiler globals are shared between concurrent executions. */
#define _POSIX_C_SOURCE 200809L
#include <unistd.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <sys/prctl.h>
#include <dirent.h>
#include <stdint.h>
#include <stdlib.h>
#include <stdio.h>
#include <signal.h>
#include <errno.h>
typedef struct { unsigned char *data; long long len; } service_slice;
static int service_fd = -1, snapshot_fd = -1;
static pid_t snapshot_pid = -1;
static int single_thread(void) {
    DIR *d = opendir("/proc/self/task"); if (!d) return 0;
    int n = 0; struct dirent *e;
    while ((e = readdir(d))) if (e->d_name[0] != '.') ++n;
    closedir(d); return n == 1;
}
static int transfer(int fd, unsigned char *p, size_t n, int writing) {
    while (n) {
        ssize_t k = writing ? send(fd, p, n, MSG_NOSIGNAL) : read(fd, p, n);
        if (k < 0 && errno == EINTR) continue;
        if (k <= 0) return 0;
        p += k; n -= (size_t)k;
    }
    return 1;
}
long long gandr_service_init(long long fd) {
    if (fd < 3 || fd > 1048576 || !single_thread()) return 0;
    int type = 0; socklen_t n = sizeof type;
    if (getsockopt((int)fd, SOL_SOCKET, SO_TYPE, &type, &n) || type != SOCK_STREAM) return 0;
    service_fd = (int)fd; return 1;
}
long long gandr_service_read(long long channel, service_slice out) {
    int fd = channel ? snapshot_fd : service_fd;
    uint32_t n; if (fd < 0 || !transfer(fd, (unsigned char *)&n, sizeof n, 0)) return -1;
    if (n > 1048576 || n > (uint64_t)out.len) return -1;
    if (!transfer(fd, out.data, n, 0)) return -1;
    return n;
}
long long gandr_service_write(long long channel, service_slice data) {
    int fd = channel ? snapshot_fd : service_fd;
    if (fd < 0 || data.len < 0 || data.len > 1048576) return 0;
    uint32_t n = (uint32_t)data.len;
    return transfer(fd, (unsigned char *)&n, sizeof n, 1) && transfer(fd, data.data, n, 1);
}
void gandr_snapshot_stop(void) {
    if (snapshot_fd >= 0) { close(snapshot_fd); snapshot_fd = -1; }
    if (snapshot_pid > 0) {
        kill(snapshot_pid, SIGTERM);
        while (waitpid(snapshot_pid, NULL, 0) < 0 && errno == EINTR) {}
        snapshot_pid = -1;
    }
}
static void parent_death(pid_t parent) {
    if (prctl(PR_SET_PDEATHSIG, SIGKILL) || getppid() != parent) _exit(125);
}
long long gandr_snapshot_fork(void) {
    if (!single_thread()) return -1;
    int pair[2]; if (socketpair(AF_UNIX, SOCK_STREAM, 0, pair)) return -1;
    fflush(NULL); pid_t parent = getpid(), p = fork();
    if (p < 0) { close(pair[0]); close(pair[1]); return -1; }
    if (!p) {
        parent_death(parent); close(pair[0]); close(service_fd); service_fd = -1;
        snapshot_fd = pair[1]; snapshot_pid = -1; return 0;
    }
    close(pair[1]); snapshot_fd = pair[0]; snapshot_pid = p; return p;
}
long long gandr_compile_fork(void) {
    if (!single_thread()) return -1;
    fflush(NULL); pid_t parent = getpid(), p = fork();
    if (!p) { parent_death(parent); close(snapshot_fd); snapshot_fd = -1; }
    return p;
}
long long gandr_compile_wait(long long child) {
    if (child <= 0) return 125;
    int status; pid_t p;
    do { p = waitpid((pid_t)child, &status, 0); } while (p < 0 && errno == EINTR);
    if (p < 0) return 125;
    return WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status);
}
