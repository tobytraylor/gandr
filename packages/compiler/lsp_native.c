/* Native I/O/process capabilities only. Protocol and analysis are Goose-owned. */
#define _POSIX_C_SOURCE 200809L
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <unistd.h>
#include <poll.h>
#include <signal.h>
#include <sys/wait.h>
#include <limits.h>
#include <time.h>
#include <errno.h>
#ifdef __linux__
#include <sys/prctl.h>
#endif
typedef struct { unsigned char *data; long long len; } lsp_slice;
static int worker_fd = -1;
static pid_t worker_pid = -1;
static int worker_requires_success = 0;
static int worker_poll_input = 1;
static long long worker_deadline = 0;
static unsigned char stdin_bytes[1056768];
static size_t stdin_length = 0;
static unsigned char control_bytes[1048576];
static size_t control_length = 0;
static int control_ready = 0;
static unsigned char worker_output[524288];
static size_t worker_output_length = 0;
static unsigned char deferred_bytes[16][1048576];
static size_t deferred_length[16];
static int deferred_head = 0, deferred_count = 0;
static int last_read_deferred = 0;

enum { LSP_WORKER_DONE = 1, LSP_INPUT_READY = 2, LSP_WORKER_TIMEOUT = 3, LSP_WORKER_FAILED = 4 };
static long long milliseconds(void);

static int find_header(size_t *header_end, long long *content_length) {
    size_t i;
    for (i = 0; i + 3 < stdin_length; ++i) {
        if (stdin_bytes[i] == '\r' && stdin_bytes[i+1] == '\n' &&
            stdin_bytes[i+2] == '\r' && stdin_bytes[i+3] == '\n') {
            *header_end = i + 4; break;
        }
    }
    if (i + 3 >= stdin_length) return stdin_length >= 4096 ? -1 : 0;
    if (*header_end > 4096) return -1;
    *content_length = -1;
    size_t line = 0;
    while (line < *header_end) {
        size_t end = line;
        while (end < *header_end && stdin_bytes[end] != '\n') end++;
        if (end == line || end > *header_end) return -1;
        if (end >= line + 15 && !strncasecmp((char*)stdin_bytes + line, "Content-Length:", 15)) {
            char text[64]; size_t value_start = line + 15;
            while (value_start < end && (stdin_bytes[value_start] == ' ' || stdin_bytes[value_start] == '\t')) value_start++;
            size_t n = end - value_start;
            if (n >= sizeof text) return -1;
            memcpy(text, stdin_bytes + value_start, n); text[n] = 0;
            char *tail; errno = 0; long long value = strtoll(text, &tail, 10);
            while (*tail == '\r' || *tail == '\n' || *tail == ' ' || *tail == '\t') tail++;
            if (errno || *tail || value < 0 || *content_length >= 0) return -1;
            *content_length = value;
        }
        line = end + 1;
    }
    if (*content_length <= 0 || *content_length > 1048576) return -1;
    return 1;
}

static int take_frame(unsigned char *out, size_t cap, long long *length) {
    size_t header_end = 0; long long body = -1; int found = find_header(&header_end, &body);
    if (found <= 0) return found;
    if ((size_t)body > cap || stdin_length < header_end + (size_t)body) return stdin_length >= header_end + (size_t)body ? -1 : 0;
    memcpy(out, stdin_bytes + header_end, (size_t)body); *length = body;
    size_t used = header_end + (size_t)body;
    memmove(stdin_bytes, stdin_bytes + used, stdin_length - used); stdin_length -= used;
    return 1;
}

static int fill_stdin(int timeout_ms) {
    struct pollfd p = {STDIN_FILENO, POLLIN, 0}; int result;
    do { result = poll(&p, 1, timeout_ms); } while (result < 0 && errno == EINTR);
    if (result <= 0) return result;
    ssize_t n = read(STDIN_FILENO, stdin_bytes + stdin_length, sizeof stdin_bytes - stdin_length);
    if (n > 0) { stdin_length += (size_t)n; return 1; }
    if (n == 0) return -2;
    return errno == EINTR || errno == EAGAIN ? 0 : -1;
}

static long long read_frame(lsp_slice out) {
    if (deferred_count) {
        last_read_deferred = 1;
        size_t n = deferred_length[deferred_head];
        if (n > (size_t)out.len) return -1;
        memcpy(out.data, deferred_bytes[deferred_head], n);
        deferred_head = (deferred_head + 1) % 16; deferred_count--; return (long long)n;
    }
    last_read_deferred = 0;
    for (;;) {
        long long length = 0; int status = take_frame(out.data, (size_t)out.len, &length);
        if (status == 1) return length;
        if (status < 0) return -1;
        int filled = fill_stdin(-1); if (filled == -2) return stdin_length ? -1 : 0; if (filled < 0) return -1;
    }
}
long long gandr_lsp_cwd(lsp_slice out) {
    if(out.len<1 || !getcwd((char*)out.data,(size_t)out.len))return -1;
    return (long long)strlen((char*)out.data);
}
long long gandr_lsp_read(lsp_slice out) {
    return read_frame(out);
}
long long gandr_lsp_was_deferred(void) { return last_read_deferred; }
void gandr_lsp_flush(void) { fflush(stdout); }
long long gandr_lsp_fork(void) {
    int fds[2]; if (pipe(fds)) return -1;
    fflush(NULL); pid_t pid=fork();
    if (pid<0) {close(fds[0]);close(fds[1]);return -1;}
    if (!pid) {
#ifdef __linux__
        if (prctl(PR_SET_PDEATHSIG, SIGKILL) || getppid()==1) _exit(125);
#endif
        close(fds[0]);if(dup2(fds[1],STDOUT_FILENO)<0)_exit(125);close(fds[1]);close(STDIN_FILENO);return 0;}
    close(fds[1]);worker_pid=pid;worker_fd=fds[0];worker_requires_success=0;worker_poll_input=1;worker_output_length=0;worker_deadline=milliseconds()+3000;return pid;
}
long long gandr_lsp_take_input(lsp_slice out) {
    if (control_ready) {
        if (control_length > (size_t)out.len) return -1;
        memcpy(out.data, control_bytes, control_length); control_ready = 0;
        return (long long)control_length;
    }
    if (!deferred_count) return -1;
    size_t length = deferred_length[deferred_head];
    if (length > (size_t)out.len) return -1;
    memcpy(out.data, deferred_bytes[deferred_head], length);
    deferred_head = (deferred_head + 1) % 16; deferred_count--;
    return (long long)length;
}
long long gandr_lsp_defer_input(lsp_slice input) {
    if (input.len < 0 || input.len > 1048576 || deferred_count >= 16) return -1;
    int slot = (deferred_head + deferred_count) % 16;
    memcpy(deferred_bytes[slot], input.data, (size_t)input.len); deferred_length[slot] = (size_t)input.len; deferred_count++;
    return 0;
}
long long gandr_lsp_abort(void) {
    if (worker_fd < 0 || worker_pid <= 0) return -1;
    close(worker_fd); worker_fd = -1; kill(worker_pid, SIGKILL);
    int status; while (waitpid(worker_pid, &status, 0) < 0 && errno == EINTR) {}
    worker_pid = -1; worker_requires_success = 0; worker_output_length = 0; worker_deadline = 0; return 0;
}
/* Called only inside the isolated LSP worker. Use the installed SDK peer,
   never PATH, a shell, or a source file as formatter input. The outer worker's
   deadline also bounds stdin delivery; the peer dies with its worker. */
long long gandr_lsp_format_start(lsp_slice input, lsp_slice path,
                                long long width, long long tabs, long long print_width) {
    char executable[PATH_MAX], filename[8193], indent[32], columns[32];
    ssize_t n=readlink("/proc/self/exe",executable,sizeof executable-1);
    if(n<=0 || n>=(ssize_t)sizeof executable-1 || path.len<0 || path.len>8192 ||
       memchr(path.data,0,(size_t)path.len))return -1;
    executable[n]=0;char *slash=strrchr(executable,'/');
    if(!slash || (size_t)(slash-executable)+8>=sizeof executable)return -1;
    strcpy(slash+1,"gsxfmt");
    memcpy(filename,path.data,(size_t)path.len);filename[path.len]=0;
    snprintf(indent,sizeof indent,"%lld",width);snprintf(columns,sizeof columns,"%lld",print_width);
    int source[2],output[2];if(pipe(source))return -1;
    int reader=source[0];source[0]=source[1];source[1]=reader;
    if(pipe(output)){close(source[0]);close(source[1]);return -1;}
    pid_t parent=getpid();pid_t pid=fork();
    if(pid<0){close(source[0]);close(source[1]);close(output[0]);close(output[1]);return -1;}
    if(!pid){
#ifdef __linux__
        if(prctl(PR_SET_PDEATHSIG,SIGKILL) || getppid()!=parent)_exit(125);
#endif
        close(source[0]);close(output[0]);
        if(dup2(source[1],STDIN_FILENO)<0 || dup2(output[1],STDOUT_FILENO)<0)_exit(125);
        if(source[1]>2)close(source[1]);
        if(output[1]>2)close(output[1]);
        char *argv[]={executable,"-","--stdin-filepath",filename,"--indent-width",indent,"--print-width",columns,tabs?"--tabs":NULL,NULL};
        execv(executable,argv);_exit(127);
    }
    close(source[1]);close(output[1]);size_t sent=0;
    /* This process is already the expendable formatting worker. An early
       peer exit becomes a failed edit, never a SIGPIPE in the LSP master. */
    signal(SIGPIPE,SIG_IGN);
    while(sent<(size_t)input.len){
        ssize_t written=write(source[0],input.data+sent,(size_t)input.len-sent);
        if(written<0 && errno==EINTR)continue;
        if(written<=0){close(source[0]);close(output[0]);kill(pid,SIGKILL);while(waitpid(pid,NULL,0)<0 && errno==EINTR){}return -1;}
        sent+=(size_t)written;
    }
    close(source[0]);worker_pid=pid;worker_fd=output[0];worker_requires_success=1;worker_poll_input=0;worker_output_length=0;worker_deadline=milliseconds()+3000;return pid;
}
static long long milliseconds(void) {struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return (long long)t.tv_sec*1000+t.tv_nsec/1000000;}
long long gandr_lsp_collect(lsp_slice out, int *control_status) {
    if(worker_fd<0 || worker_pid<=0)return -1;
    int failed=0;int timed_out=0;
    if (!worker_deadline) worker_deadline=milliseconds()+3000;
    if (control_status) *control_status = LSP_WORKER_FAILED;
    if (worker_deadline-milliseconds() <= 0) { failed=1; timed_out=1; goto collect_failed; }
    /* gandr_lsp_read may have read ahead complete frames from the same pipe;
       inspect the raw buffer before polling the descriptor again. */
    long long buffered_length = 0; int buffered = worker_poll_input ? take_frame(control_bytes, sizeof control_bytes, &buffered_length) : 0;
    if (buffered < 0) { failed = 1; }
    else if (buffered == 1) {
        control_length = (size_t)buffered_length; control_ready = 1;
        if (control_status) *control_status = LSP_INPUT_READY;
        return 0;
    }
    if (failed) goto collect_failed;
    while(1) {
        long long left=worker_deadline-milliseconds();if(left<=0){failed=1;timed_out=1;break;}
        long long ready_length = 0; int ready = worker_poll_input ? take_frame(control_bytes, sizeof control_bytes, &ready_length) : 0;
        if (ready < 0) { failed=1; break; }
        if (ready == 1) { control_length=(size_t)ready_length; control_ready=1; if (control_status) *control_status=LSP_INPUT_READY; return 0; }
        struct pollfd p[2]={{STDIN_FILENO,POLLIN,0},{worker_fd,POLLIN,0}};
        if (!worker_poll_input) p[0].fd=worker_fd;
        int result=poll(p,worker_poll_input ? 2 : 1,(int)left);
        if(result<0 && errno==EINTR)continue;
        if(result<=0){failed=1;timed_out=result==0;break;}
        /* Prefer stdin so a cancellation already buffered with worker output
           cannot be hidden behind a completed analysis response. */
        if (worker_poll_input && (p[0].revents & (POLLIN|POLLHUP|POLLERR))) {
            int filled = fill_stdin(0); if (filled == -2) { failed = 1; break; }
            if (filled < 0) { failed = 1; break; }
            long long input_length = 0; int parsed = take_frame(control_bytes, sizeof control_bytes, &input_length);
            if (parsed < 0) { failed = 1; break; }
            if (parsed == 1) { if (input_length > (long long)sizeof deferred_bytes[0]) { failed = 1; break; }
                /* Put the complete frame in the one-shot control slot. */
                control_length = (size_t)input_length; control_ready = 1;
                if (control_status) *control_status = LSP_INPUT_READY;
                return 0;
            }
        }
        int worker_index = worker_poll_input ? 1 : 0;
        if (!(p[worker_index].revents & (POLLIN|POLLHUP|POLLERR))) continue;
        unsigned char bytes[4096];ssize_t n=read(worker_fd,bytes,sizeof bytes);
        if(n<0 && errno==EINTR)continue;
        if(n<0){failed=1;break;}if(!n)break;
        if(worker_output_length+(size_t)n>sizeof worker_output){failed=1;break;}
        memcpy(worker_output+worker_output_length,bytes,(size_t)n);worker_output_length+=(size_t)n;
    }
collect_failed:
    close(worker_fd);worker_fd=-1;
    int status=0;
    if(failed)kill(worker_pid,SIGKILL);
    for (;;) {
        pid_t waited=waitpid(worker_pid,&status,WNOHANG);
        if (waited==worker_pid) break;
        if (waited<0 && errno!=EINTR) { failed=1; break; }
        if (milliseconds() >= worker_deadline) {
            kill(worker_pid,SIGKILL); timed_out=1;
            while(waitpid(worker_pid,&status,0)<0 && errno==EINTR){}
            failed=1; break;
        }
        struct timespec pause={0,1000000}; nanosleep(&pause,NULL);
    }
    worker_pid=-1;
    int bad=failed || !WIFEXITED(status) || WEXITSTATUS(status)>(worker_requires_success?0:1);
    worker_requires_success=0; worker_deadline=0;
    if (bad || worker_output_length > (size_t)out.len) { worker_output_length = 0; if (control_status) *control_status = timed_out ? LSP_WORKER_TIMEOUT : LSP_WORKER_FAILED; return -1; }
    memcpy(out.data, worker_output, worker_output_length); long long total = (long long)worker_output_length; worker_output_length = 0;
    if (control_status) *control_status = LSP_WORKER_DONE;
    return total;
}
