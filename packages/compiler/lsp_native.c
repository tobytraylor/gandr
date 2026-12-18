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
#include <time.h>
#include <errno.h>
#ifdef __linux__
#include <sys/prctl.h>
#endif
typedef struct { unsigned char *data; long long len; } lsp_slice;
static int worker_fd = -1;
static pid_t worker_pid = -1;
long long gandr_lsp_cwd(lsp_slice out) {
    if(out.len<1 || !getcwd((char*)out.data,(size_t)out.len))return -1;
    return (long long)strlen((char*)out.data);
}
long long gandr_lsp_read(lsp_slice out) {
    char line[4096]; long long length = -1; size_t header = 0;
    while (fgets(line, sizeof line, stdin)) {
        size_t n = strlen(line); header += n;
        if (header > 8192 || !n || line[n-1] != '\n') return -1;
        if (!strcmp(line,"\r\n") || !strcmp(line,"\n")) break;
        if (!strncasecmp(line,"Content-Length:",15)) {
            char *end; errno=0; long long value=strtoll(line+15,&end,10);
            while (*end==' ' || *end=='\r' || *end=='\n') ++end;
            if (errno || *end || length>=0 || value<0) return -1;
            length=value;
        }
    }
    if (feof(stdin) && header==0) return 0;
    if (length<=0 || length>out.len) return -1;
    size_t n=fread(out.data,1,(size_t)length,stdin);
    return n==(size_t)length ? length : -1;
}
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
    close(fds[1]);worker_pid=pid;worker_fd=fds[0];return pid;
}
static long long milliseconds(void) {struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return (long long)t.tv_sec*1000+t.tv_nsec/1000000;}
long long gandr_lsp_collect(lsp_slice out) {
    if(worker_fd<0 || worker_pid<=0)return -1;
    long long total=0,deadline=milliseconds()+3000;int failed=0;
    while(1) {
        long long left=deadline-milliseconds();if(left<=0){failed=1;break;}
        struct pollfd p={worker_fd,POLLIN,0};int result=poll(&p,1,(int)left);
        if(result<0 && errno==EINTR)continue;
        if(result<=0){failed=1;break;}
        unsigned char bytes[4096];ssize_t n=read(worker_fd,bytes,sizeof bytes);
        if(n<0 && errno==EINTR)continue;
        if(n<0){failed=1;break;}if(!n)break;
        if(total+n>out.len){failed=1;break;}
        memcpy(out.data+total,bytes,(size_t)n);total+=n;
    }
    close(worker_fd);worker_fd=-1;
    int status=0;
    if(failed)kill(worker_pid,SIGKILL);
    while(waitpid(worker_pid,&status,0)<0 && errno==EINTR){}
    worker_pid=-1;
    return failed || !WIFEXITED(status) || WEXITSTATUS(status)>1 ? -1 : total;
}
