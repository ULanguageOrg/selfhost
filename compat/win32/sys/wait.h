/* Stub sys/wait.h for MinGW cross-compilation.
 * The selfhost compiler does not use waitpid/WEXITSTATUS. */
#ifndef _COMPAT_SYS_WAIT_H
#define _COMPAT_SYS_WAIT_H
#define WIFEXITED(s)   1
#define WEXITSTATUS(s) 0
static inline int waitpid(int p, int *s, int o) { (void)p;(void)s;(void)o; return -1; }
#endif
