// The installed app. It holds no app code itself: it loads the newest Deck.dylib, either the one next to it or an
// update in the home folder (see src/KDVersions.h). So updates need no root; only changes here, in Info.plist or in the
// entitlements do. An update that fails to load, or dies twice right after starting, is left out from then on.
#include <dlfcn.h>
#include <libgen.h>
#include <mach-o/dyld.h>
#include "../src/KDVersions.h"
// Links UIKit into the launcher. Without it, ElleKit sees a program without UIKit at launch and loads no UIKit tweaks
// (keyboard themes, for example), because Deck.dylib brings UIKit in too late.
extern int UIApplicationMain(int, char **, void *, void *);
__attribute__((used)) static int (*const linkUIKit)(int, char **, void *, void *) = UIApplicationMain;
typedef int (*Main)(int, char **);
static Main load(const char *path) { void *h = dlopen(path, RTLD_NOW); Main m = h ? (Main)dlsym(h, "KDMain") : NULL; if (!m) fprintf(stderr, "Claude Deck: %s\n", dlerror() ?: "no KDMain"); return m; }
static void markBad(const char *v) { char p[1024]; snprintf(p, sizeof p, "%s/%s/bad", KDVersionsDir(), v); FILE *f = fopen(p, "w"); if (f) fclose(f); }
int main(int argc, char **argv) {
    char v[64], p[1024], was[64] = "", mark[1024]; int tries = 0; snprintf(mark, sizeof mark, "%s/starting", KDVersionsDir());
    FILE *f = fopen(mark, "r"); if (f) { if (fscanf(f, "%63s %d", was, &tries) != 2) tries = 0; fclose(f); }
    for (int i = 0; i < 20 && KDNewest(KD_VERSION, 0, v, sizeof v); i++) {
        int n = strcmp(v, was) ? 0 : tries; f = n < 2 ? fopen(mark, "w") : NULL;
        if (!f) { markBad(v); snprintf(p, sizeof p, "%s/%s/bad", KDVersionsDir(), v); if (access(p, F_OK)) break; continue; }   // without a marker there is no protection, so don't try
        fprintf(f, "%s %d", v, n + 1); fclose(f); snprintf(p, sizeof p, "%s/%s/" KD_LIB, KDVersionsDir(), v);
        Main m = load(p); if (m) return m(argc, argv); markBad(v); snprintf(p, sizeof p, "%s/%s/bad", KDVersionsDir(), v); if (access(p, F_OK)) break;
    }
    unlink(mark); char exe[1024]; uint32_t n = sizeof exe; if (_NSGetExecutablePath(exe, &n)) return 1;
    snprintf(p, sizeof p, "%s/" KD_LIB, dirname(exe)); Main m = load(p); return m ? m(argc, argv) : 1;
}
