#include <sys/ioctl.h>
#include <unistd.h>

int gandr_output_is_tty(void) { return isatty(STDERR_FILENO); }

long long gandr_output_columns(void) {
    struct winsize size = {0};
    return ioctl(STDERR_FILENO, TIOCGWINSZ, &size) == 0 ? size.ws_col : 0;
}
