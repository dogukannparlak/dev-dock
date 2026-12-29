#include "DevDockPTY.h"
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <sys/wait.h>
#include <termios.h>
#include <unistd.h>
#include <util.h>

// forkpty ile execve arasında Swift çalışma zamanına geri dönülmez.
static void child_failed(int fd) {
    int code = errno;
    while (write(fd, &code, sizeof code) < 0 && errno == EINTR) {}
    _exit(127);
}

int devdock_open_pty(const char *directory, char **argv, char **envp, pid_t *child, int *master) {
    int status[2];
    if (pipe(status) < 0) return errno;
    int error = 0;
    if (status[0] < 3 || status[1] < 3) {
        error = EBADF;
    } else if (fcntl(status[1], F_SETFD, FD_CLOEXEC) < 0) {
        error = errno;
    }
    if (error) {
        close(status[0]);
        close(status[1]);
        return error;
    }

    int maxfd = getdtablesize();
    struct winsize size = {.ws_row = 30, .ws_col = 100};
    pid_t pid = forkpty(master, NULL, NULL, &size);
    if (pid == 0) {
        for (int fd = 3; fd < maxfd; fd++) {
            if (fd != status[1]) close(fd);
        }
        sigset_t empty;
        sigemptyset(&empty);
        sigprocmask(SIG_SETMASK, &empty, NULL);
        int signals[] = { SIGTERM, SIGINT, SIGQUIT, SIGPIPE, SIGHUP };
        for (size_t i = 0; i < sizeof signals / sizeof signals[0]; i++) signal(signals[i], SIG_DFL);
        struct termios settings;
        if (tcgetattr(0, &settings) < 0) child_failed(status[1]);
        settings.c_lflag &= ~(ECHO | ECHONL);
        if (tcsetattr(0, TCSANOW, &settings) < 0 || chdir(directory) < 0) child_failed(status[1]);
        execve(argv[0], argv, envp);
        child_failed(status[1]);
    }
    if (pid < 0) error = errno;
    close(status[1]);
    if (pid > 0) {
        ssize_t count;
        do {
            count = read(status[0], &error, sizeof error);
        } while (count < 0 && errno == EINTR);
        if (count < 0 || (count > 0 && count != sizeof error)) error = EIO;
        if (!error && (fcntl(*master, F_SETFD, FD_CLOEXEC) < 0 ||
                       fcntl(*master, F_SETFL, O_NONBLOCK) < 0)) error = errno;
        if (error) {
            close(*master);
            kill(pid, SIGKILL);
            while (waitpid(pid, NULL, 0) < 0 && errno == EINTR) {}
        } else {
            *child = pid;
        }
    }
    close(status[0]);
    return error;
}
