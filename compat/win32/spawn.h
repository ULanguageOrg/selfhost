/* Stub spawn.h for MinGW cross-compilation.
 * The selfhost compiler does not use posix_spawn. */
#ifndef _COMPAT_SPAWN_H
#define _COMPAT_SPAWN_H
#include <stdint.h>
typedef struct { char _dummy; } posix_spawn_file_actions_t;
static inline int posix_spawn_file_actions_init(posix_spawn_file_actions_t *a) { (void)a; return -1; }
static inline int posix_spawn_file_actions_destroy(posix_spawn_file_actions_t *a) { (void)a; return -1; }
static inline int posix_spawn_file_actions_adddup2(posix_spawn_file_actions_t *a, int f, int n) { (void)a;(void)f;(void)n; return -1; }
static inline int posix_spawn_file_actions_addchdir_np(posix_spawn_file_actions_t *a, const char *p) { (void)a;(void)p; return -1; }
static inline int posix_spawnp(int *p, const char *f, const posix_spawn_file_actions_t *a, void *b, char *const *c, char *const *d) { (void)p;(void)f;(void)a;(void)b;(void)c;(void)d; return -1; }
#endif
