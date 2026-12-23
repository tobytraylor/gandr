#define _POSIX_C_SOURCE 200809L
#include <assert.h>
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#include "../packages/compiler/lsp_native.c"

static void send_frame(int fd, const char *body) {
    char header[64]; int n = snprintf(header, sizeof header, "Content-Length: %zu\r\n\r\n", strlen(body));
    assert(write(fd, header, (size_t)n) == n);
    assert(write(fd, body, strlen(body)) == (ssize_t)strlen(body));
}

static pid_t start_child(int output_mode) {
    pid_t child = (pid_t)gandr_lsp_fork();
    if (child == 0) {
        if (output_mode && output_mode != 4) {
            assert(write(STDOUT_FILENO, "abc", 3) == 3);
            struct timespec short_wait = {0, 100000000}; nanosleep(&short_wait, NULL);
            assert(write(STDOUT_FILENO, "def", 3) == 3);
        }
        if (output_mode == 2) { struct timespec long_wait = {4, 0}; nanosleep(&long_wait, NULL); }
        if (output_mode == 3) { close(STDOUT_FILENO); struct timespec long_wait = {4, 0}; nanosleep(&long_wait, NULL); }
        if (output_mode == 4) { struct timespec long_wait = {4, 0}; nanosleep(&long_wait, NULL); }
        _exit(0);
    }
    assert(child > 0);
    return child;
}

static pid_t delayed_input(int fd, const char *body) {
    pid_t child=fork(); assert(child>=0);
    if (!child) { struct timespec wait={0,50000000}; nanosleep(&wait,NULL); send_frame(fd,body); _exit(0); }
    return child;
}

int main(void) {
    int input[2]; assert(pipe(input) == 0); assert(dup2(input[0], STDIN_FILENO) == STDIN_FILENO); close(input[0]);
    unsigned char output[524288]; unsigned char frame[1048576]; int status = 0;

    /* Buffered request + matching cancel: input wins over worker output. */
    start_child(1); struct pollfd worker_ready={worker_fd,POLLIN,0}; assert(poll(&worker_ready,1,1000) == 1);
    send_frame(input[1], "regular"); send_frame(input[1], "cancel");
    assert(gandr_lsp_collect((lsp_slice){output, sizeof output}, &status) == 0 && status == LSP_INPUT_READY);
    assert(gandr_lsp_take_input((lsp_slice){frame, sizeof frame}) == 7 && !memcmp(frame, "regular", 7));
    assert(gandr_lsp_defer_input((lsp_slice){frame, 7}) == 0);
    assert(gandr_lsp_collect((lsp_slice){output, sizeof output}, &status) == 0 && status == LSP_INPUT_READY);
    assert(gandr_lsp_take_input((lsp_slice){frame, sizeof frame}) == 6 && !memcmp(frame, "cancel", 6));
    assert(gandr_lsp_abort() == 0);
    assert(gandr_lsp_read((lsp_slice){frame, sizeof frame}) == 7 && !memcmp(frame, "regular", 7));
    assert(waitpid(-1, NULL, WNOHANG) < 0 && errno == ECHILD);

    /* Partial worker output survives an unrelated input yield. */
    start_child(1); pid_t feeder=delayed_input(input[1], "defer");
    assert(gandr_lsp_collect((lsp_slice){output, sizeof output}, &status) == 0 && status == LSP_INPUT_READY);
    assert(worker_output_length == 3 && !memcmp(worker_output, "abc", 3));
    long long deferred_input = gandr_lsp_take_input((lsp_slice){frame, sizeof frame});
    assert(deferred_input == 5 && !memcmp(frame, "defer", 5));
    assert(gandr_lsp_defer_input((lsp_slice){frame, 5}) == 0);
    assert(waitpid(feeder, NULL, 0) == feeder);
    long long length = gandr_lsp_collect((lsp_slice){output, sizeof output}, &status);
    assert(status == LSP_WORKER_DONE && length == 6 && !memcmp(output, "abcdef", 6));
    assert(gandr_lsp_read((lsp_slice){frame, sizeof frame}) == 5 && !memcmp(frame, "defer", 5));

    /* The deadline is per child, not restarted by unrelated input. */
    start_child(2); send_frame(input[1], "tick");
    assert(gandr_lsp_collect((lsp_slice){output, sizeof output}, &status) == 0 && status == LSP_INPUT_READY);
    assert(gandr_lsp_take_input((lsp_slice){frame, sizeof frame}) == 4);
    assert(gandr_lsp_defer_input((lsp_slice){frame, 4}) == 0);
    struct timespec deadline_wait = {3, 200000000}; nanosleep(&deadline_wait, NULL);
    assert(gandr_lsp_collect((lsp_slice){output, sizeof output}, &status) < 0 && status == LSP_WORKER_TIMEOUT);
    assert(waitpid(-1, NULL, WNOHANG) < 0 && errno == ECHILD);
    assert(gandr_lsp_read((lsp_slice){frame, sizeof frame}) == 4 && !memcmp(frame, "tick", 4));
    /* An actual quiet poll timeout reports TIMEOUT, not generic failure. */
    start_child(4); worker_deadline=milliseconds()+30;
    assert(gandr_lsp_collect((lsp_slice){output,sizeof output},&status)<0 && status==LSP_WORKER_TIMEOUT);
    assert(waitpid(-1,NULL,WNOHANG)<0 && errno==ECHILD);
    /* Formatter-style worker polling never consults parent stdin. */
    start_child(1); worker_poll_input=0;
    long long formatted=gandr_lsp_collect((lsp_slice){output, sizeof output}, &status);
    assert(status == LSP_WORKER_DONE && formatted == 6 && !memcmp(output,"abcdef",6));
    /* EOF cannot bypass the worker deadline while the child lingers. */
    start_child(3);
    assert(gandr_lsp_collect((lsp_slice){output, sizeof output}, &status) < 0 && status == LSP_WORKER_TIMEOUT);
    assert(waitpid(-1, NULL, WNOHANG) < 0 && errno == ECHILD);
    /* Queue bound is explicit, and an active worker is always cleaned first. */
    start_child(2);
    for (int i=0; i<16; ++i) { frame[0]=(unsigned char)i; assert(gandr_lsp_defer_input((lsp_slice){frame,1}) == 0); }
    assert(gandr_lsp_defer_input((lsp_slice){frame,1}) < 0);
    assert(gandr_lsp_abort() == 0); assert(waitpid(-1, NULL, WNOHANG) < 0 && errno == ECHILD);
    for (int i=0; i<16; ++i) assert(gandr_lsp_take_input((lsp_slice){frame,sizeof frame}) == 1);
    /* The admitted body limit excludes its framing header. */
    pid_t writer=fork(); assert(writer>=0);
    if (!writer) {
        char *body=malloc(sizeof frame+1); assert(body);
        memset(body,'x',sizeof frame); body[sizeof frame]=0;
        char header[64]; int header_len=snprintf(header,sizeof header,"Content-Length: %zu\r\n\r\n",sizeof frame);
        assert(write(input[1],header,(size_t)header_len)==header_len);
        size_t sent=0;
        while(sent<sizeof frame) { ssize_t n=write(input[1],body+sent,sizeof frame-sent); if(n<0 && errno==EINTR)continue; assert(n>0); sent+=(size_t)n; }
        free(body); _exit(0);
    }
    assert(gandr_lsp_read((lsp_slice){frame,sizeof frame})==(long long)sizeof frame);
    assert(frame[0]=='x' && frame[sizeof frame-1]=='x');
    assert(waitpid(writer,NULL,0)==writer);
    /* Reject an unterminated oversized header without waiting for EOF. */
    memset(frame,'x',4096); assert(write(input[1],frame,4096)==4096);
    assert(gandr_lsp_read((lsp_slice){frame,sizeof frame})<0);
    close(input[1]); puts("PASS native LSP transport priority, partial output, formatter polling, abort, deadline and overflow"); return 0;
}
