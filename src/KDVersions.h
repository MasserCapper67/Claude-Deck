// Shared by the launcher (plain C, before any app code is loaded) and the app.
// Updates live in KD_VERSIONS/<version>/ (Deck.dylib, term/, notes.txt). A file `bad` in there means it failed to start.
// KD_VERSIONS/starting holds "<version> <tries>" from launch until the app has run for a few seconds.
#include <dirent.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#ifndef KD_VERSION
#define KD_VERSION "1.0.0"
#endif
#define KD_LIB "Deck.dylib"
static inline const char *KDVersionsDir(void) {
#ifdef KD_TEST
    if (getenv("KD_VERSIONS")) return getenv("KD_VERSIONS");
#endif
    return "/var/jb/var/mobile/.local/share/claudedeck";
}
static inline int KDVerCmp(const char *a, const char *b) {
    int x[3] = {0}, y[3] = {0}; sscanf(a, "%d.%d.%d", x, x + 1, x + 2); sscanf(b, "%d.%d.%d", y, y + 1, y + 2);
    for (int i = 0; i < 3; i++) if (x[i] != y[i]) return x[i] < y[i] ? -1 : 1; return 0;
}
/// Only files of this user that nobody else can change are loaded.
static inline int KDSafe(const char *p, int dir) { struct stat s; return !lstat(p, &s) && (dir ? S_ISDIR(s.st_mode) : S_ISREG(s.st_mode)) && (s.st_uid == getuid() || !s.st_uid) && !(s.st_mode & 022); }
/// The newest version above `than`. bad: 0 skips the ones that failed, 1 looks only at those.
static inline int KDNewest(const char *than, int bad, char *out, size_t n) {
    const char *root = KDVersionsDir(); int found = 0; char p[1024]; DIR *d = KDSafe(root, 1) ? opendir(root) : NULL; if (!d) return 0; snprintf(out, n, "%s", than);
    for (struct dirent *e; (e = readdir(d));) {
        if (e->d_name[0] < '0' || e->d_name[0] > '9' || strspn(e->d_name, "0123456789.") != strlen(e->d_name) || KDVerCmp(e->d_name, out) <= 0) continue;
        snprintf(p, sizeof p, "%s/%s", root, e->d_name); if (!KDSafe(p, 1)) continue; snprintf(p, sizeof p, "%s/%s/" KD_LIB, root, e->d_name); if (!KDSafe(p, 0)) continue;
        snprintf(p, sizeof p, "%s/%s/bad", root, e->d_name); if ((access(p, F_OK) == 0) != (bad != 0)) continue; snprintf(out, n, "%s", e->d_name); found = 1;
    }
    closedir(d); return found;
}
