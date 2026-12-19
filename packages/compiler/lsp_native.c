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
    close(fds[1]);worker_pid=pid;worker_fd=fds[0];worker_requires_success=0;return pid;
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
    close(source[0]);worker_pid=pid;worker_fd=output[0];worker_requires_success=1;return pid;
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
    int bad=failed || !WIFEXITED(status) || WEXITSTATUS(status)>(worker_requires_success?0:1);
    worker_requires_success=0;return bad ? -1 : total;
}
