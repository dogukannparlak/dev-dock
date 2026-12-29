#pragma once

#include <sys/types.h>

int devdock_open_pty(const char *directory, char **argv, char **envp, pid_t *child, int *master);
