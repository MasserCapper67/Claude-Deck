#import "KDProcess.h"
#import "KDTheme.h"
#import <spawn.h>
#import <util.h>
#import <signal.h>
#import <sys/wait.h>
#import <sys/ioctl.h>
#import <fcntl.h>
#define KD_SH @"/var/jb/bin/sh"

static NSDictionary *KDBaseEnvironment(void) {
    return @{@"HOME": KD_HOME, @"USER": @"mobile", @"LOGNAME": @"mobile", @"SHELL": @"/var/jb/usr/bin/zsh", @"LANG": @"en_US.UTF-8", @"TMPDIR": @"/var/jb/tmp",
             @"TERM": @"xterm-256color", @"COLORTERM": @"truecolor", @"THEOS": KD_HOME @"/theos",
             @"PATH": @"/var/jb/var/mobile/claude-code-ios/bin:/var/jb/usr/local/bin:/var/jb/usr/bin:/var/jb/bin:/var/jb/usr/sbin:/var/jb/sbin:/usr/bin:/bin:/usr/sbin:/sbin"};
}

NSDictionary *KDEnvironment(void) {
#ifdef KD_TEST   // tests can use a throwaway configuration
    if (getenv("CLAUDE_CONFIG_DIR")) { NSMutableDictionary *t = [KDBaseEnvironment() mutableCopy]; t[@"CLAUDE_CONFIG_DIR"] = @(getenv("CLAUDE_CONFIG_DIR")); return t; }
#endif
    return KDBaseEnvironment();
}
static char **cstrings(NSArray<NSString *> *a) {
    char **v = calloc(a.count + 1, sizeof(char *));
    for (NSUInteger i = 0; i < a.count; i++) v[i] = strdup(a[i].UTF8String);
    return v;
}
static void freeStrings(char **v) { for (char **p = v; *p; p++) free(*p); free(v); }
static pid_t launch(NSArray *argv, NSString *cwd, NSDictionary *extra, posix_spawn_file_actions_t *fa, short flags) {
    // sh does the chdir because the posix_spawn chdir action is not public on iOS
    NSArray *full = [@[KD_SH, @"-c", @"cd \"$0\" && exec \"$@\"", cwd ?: KD_HOME] arrayByAddingObjectsFromArray:argv];
    NSMutableDictionary *env = [KDEnvironment() mutableCopy]; [env addEntriesFromDictionary:extra ?: @{}];
    NSMutableArray *ev = [NSMutableArray array];
    [env enumerateKeysAndObjectsUsingBlock:^(id k, id v, BOOL *s) { [ev addObject:[NSString stringWithFormat:@"%@=%@", k, v]]; }];
    posix_spawnattr_t at; posix_spawnattr_init(&at);
    sigset_t def, none; sigemptyset(&none); sigfillset(&def); sigdelset(&def, SIGKILL); sigdelset(&def, SIGSTOP);
    posix_spawnattr_setsigdefault(&at, &def); posix_spawnattr_setsigmask(&at, &none);
    if (flags & POSIX_SPAWN_SETPGROUP) posix_spawnattr_setpgroup(&at, 0);
    posix_spawnattr_setflags(&at, flags | POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGDEF | POSIX_SPAWN_SETSIGMASK);
    char **a = cstrings(full), **e = cstrings(ev); pid_t pid = 0;
    int rc = posix_spawn(&pid, KD_SH.UTF8String, fa, &at, a, e);
    freeStrings(a); freeStrings(e); posix_spawnattr_destroy(&at);
    return rc ? -rc : pid;
}
pid_t KDSpawn(NSArray *argv, NSString *cwd, NSDictionary *extra, int in, int out, int err) {
    posix_spawn_file_actions_t fa; posix_spawn_file_actions_init(&fa);
    posix_spawn_file_actions_adddup2(&fa, in, 0); posix_spawn_file_actions_adddup2(&fa, out, 1); posix_spawn_file_actions_adddup2(&fa, err, 2);
    pid_t p = launch(argv, cwd, extra, &fa, POSIX_SPAWN_SETPGROUP);
    posix_spawn_file_actions_destroy(&fa); return p;
}
pid_t KDSpawnPty(NSArray *argv, NSString *cwd, int cols, int rows, int *master) {
    int m, s; char name[128]; struct winsize ws = {.ws_row = rows, .ws_col = cols};
    if (openpty(&m, &s, name, NULL, &ws)) return -errno;
    fcntl(m, F_SETFD, FD_CLOEXEC); fcntl(s, F_SETFD, FD_CLOEXEC);
    posix_spawn_file_actions_t fa; posix_spawn_file_actions_init(&fa);
    posix_spawn_file_actions_addopen(&fa, 0, name, O_RDWR, 0);
    posix_spawn_file_actions_adddup2(&fa, 0, 1); posix_spawn_file_actions_adddup2(&fa, 0, 2);
    // sh reopens it, because the spawn-time open happens before the new session exists
    NSArray *wrap = [@[KD_SH, @"-c", @"exec 0<>\"$0\" 1>&0 2>&0; exec \"$@\"", @(name)] arrayByAddingObjectsFromArray:argv];
    pid_t p = launch(wrap, cwd, nil, &fa, POSIX_SPAWN_SETSID);
    posix_spawn_file_actions_destroy(&fa); close(s);
    if (p < 0) close(m); else *master = m;
    return p;
}
NSString *KDQuote(NSString *s) { return [NSString stringWithFormat:@"'%@'", [s stringByReplacingOccurrencesOfString:@"'" withString:@"'\\''"]]; }
pid_t KDRun(NSString *cmd, NSString *cwd, void (^progress)(NSString *), void (^done)(int, NSString *)) {
    int p[2]; if (pipe(p)) { done(-1, @"pipe failed"); return -1; }
    int nul = open("/dev/null", O_RDONLY);
    pid_t pid = KDSpawn(@[@"/var/jb/usr/bin/zsh", @"-c", cmd], cwd, @{@"TERM": @"dumb", @"NO_COLOR": @"1"}, nul, p[1], p[1]);
    close(nul); close(p[1]); int rfd = p[0];
    if (pid < 0) { close(p[0]); done(-pid, [NSString stringWithFormat:@"Could not start: %s", strerror(-pid)]); return pid; }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSMutableData *d = [NSMutableData data]; char buf[16384]; ssize_t n; CFAbsoluteTime last = 0;
        NSString *(^text)(void) = ^{ return [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] ?: [[NSString alloc] initWithData:d encoding:NSISOLatin1StringEncoding]; };
        while ((n = read(rfd, buf, sizeof buf)) > 0 || (n < 0 && errno == EINTR)) {
            if (n > 0 && d.length < 2 << 20) [d appendBytes:buf length:n];
            if (progress && CFAbsoluteTimeGetCurrent() - last > .3) { last = CFAbsoluteTimeGetCurrent(); NSString *t = text(); dispatch_async(dispatch_get_main_queue(), ^{ progress(t); }); }
        }
        close(rfd); int st = 0; while (waitpid(pid, &st, 0) < 0 && errno == EINTR);
        NSString *t = text(); int rc = WIFEXITED(st) ? WEXITSTATUS(st) : 128 + WTERMSIG(st);
        dispatch_async(dispatch_get_main_queue(), ^{ done(rc, t); });
    });
    return pid;
}
