#import "KDStore.h"
#import "KDTheme.h"
#import <signal.h>
#import <fcntl.h>
#import <sys/stat.h>
#import <unistd.h>
#import <sys/sysctl.h>
#import <mach/mach_time.h>
@implementation KDSaved @end
@implementation KDStore
static NSMutableDictionary<NSString *, KDSaved *> *cache;
static void lines(NSData *d, void (^f)(NSData *line, BOOL *stop)) {
    const char *b = d.bytes; NSUInteger s = 0, n = d.length; BOOL stop = NO;
    while (s < n && !stop) { const char *e = memchr(b + s, '\n', n - s); NSUInteger x = e ? e - b : n; if (x > s) @autoreleasepool { f([d subdataWithRange:NSMakeRange(s, x - s)], &stop); } s = x + 1; }
}
static NSString *named(id x) { return [x isKindOfClass:NSString.class] && [x length] ? x : nil; }
+ (KDSaved *)read:(NSString *)p date:(NSDate *)date {
    NSData *all = [NSData dataWithContentsOfFile:p options:NSDataReadingMappedIfSafe error:nil]; if (!all.length) return nil;
    KDSaved *s = [KDSaved new]; s.path = p; s.date = date; s.sessionId = p.lastPathComponent.stringByDeletingPathExtension;
    NSMutableSet *forks = [NSMutableSet set]; s.forks = forks; __block NSString *ai, *custom, *last, *first; NSUInteger W = 262144; BOOL big = all.length > W * 2;
    void (^f)(NSData *, BOOL *) = ^(NSData *l, BOOL *stop) {
        // cheap filter before parsing
        static NSArray *keys; static dispatch_once_t o; dispatch_once(&o, ^{ keys = @[[@"\"ai-title\"" dataUsingEncoding:4], [@"\"custom-title\"" dataUsingEncoding:4], [@"\"last-prompt\"" dataUsingEncoding:4], [@"\"derived-from\"" dataUsingEncoding:4], [@"\"type\":\"user\"" dataUsingEncoding:4]]; });
        BOOL hit = NO; for (NSUInteger i = 0; i < 5 && !hit; i++) hit = (i < 4 || !first || !s.cwd) && [l rangeOfData:keys[i] options:0 range:NSMakeRange(0, l.length)].location != NSNotFound;
        if (!hit) return; NSDictionary *m = [NSJSONSerialization JSONObjectWithData:l options:0 error:nil]; if (![m isKindOfClass:NSDictionary.class]) return;
        NSString *t = m[@"type"];
        if ([t isEqual:@"ai-title"]) ai = named(m[@"aiTitle"]); else if ([t isEqual:@"custom-title"]) custom = named(m[@"customTitle"]); else if ([t isEqual:@"last-prompt"]) last = m[@"lastPrompt"];
        else if ([t isEqual:@"derived-from"]) { NSArray *x = m[@"sessions"]; if ([x isKindOfClass:NSArray.class]) for (NSDictionary *d in x) if ([d isKindOfClass:NSDictionary.class] && [d[@"via"] isEqual:@"fork"] && named(d[@"id"]) && ![d[@"id"] isEqual:s.sessionId]) [forks addObject:d[@"id"]]; }
        else if ([t isEqual:@"user"]) {
            if (!s.cwd) s.cwd = m[@"cwd"];
            if (!first && ![m[@"isMeta"] boolValue]) { KDTranscript *x = [KDTranscript new]; [x ingest:m]; if (x.items.firstObject.kind == KDKindUser) first = x.items.firstObject.text; }
        }
    };
    lines(big ? [all subdataWithRange:NSMakeRange(0, W)] : all, f); if (big) lines([all subdataWithRange:NSMakeRange(all.length - W, W)], f);
    if (big && !custom) {   // a long turn can leave the name megabytes before the end
        const char *b = all.bytes; NSData *key = [@"\"type\":\"custom-title\"" dataUsingEncoding:4]; NSUInteger end = all.length - W; BOOL found = NO;
        while (end > W && !found) @autoreleasepool {
            NSRange r = [all rangeOfData:key options:NSDataSearchBackwards range:NSMakeRange(W, end - W)]; if (r.location == NSNotFound) break;
            NSUInteger s0 = r.location, e0 = NSMaxRange(r); while (s0 && b[s0 - 1] != '\n') s0--; while (e0 < all.length && b[e0] != '\n') e0++;
            NSDictionary *m = [NSJSONSerialization JSONObjectWithData:[all subdataWithRange:NSMakeRange(s0, e0 - s0)] options:0 error:nil];
            if ([m isKindOfClass:NSDictionary.class] && [m[@"type"] isEqual:@"custom-title"]) { custom = named(m[@"customTitle"]); found = YES; } end = s0;
        }
    }
    if (!ai && !custom && !last && !first) return nil;   // no conversation in it
    NSString *t = custom ?: ai ?: first ?: last; t = [[t componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet] componentsJoinedByString:@" "];
    s.title = !custom && t.length > 90 ? [t substringToIndex:[t rangeOfComposedCharacterSequenceAtIndex:90].location] : t; s.cwd = s.cwd ?: KD_HOME; return s;
}
+ (NSArray *)scan {
    @synchronized (self) {
        if (!cache) cache = [NSMutableDictionary dictionary]; NSFileManager *fm = NSFileManager.defaultManager; NSString *root = KD_HOME @"/.claude/projects"; NSMutableArray *out = [NSMutableArray array];
        for (NSString *d in [fm contentsOfDirectoryAtPath:root error:nil]) for (NSString *f in [fm contentsOfDirectoryAtPath:[root stringByAppendingPathComponent:d] error:nil]) {
            if (![f.pathExtension isEqual:@"jsonl"]) continue; NSString *p = [NSString stringWithFormat:@"%@/%@/%@", root, d, f]; NSDate *m = [fm attributesOfItemAtPath:p error:nil].fileModificationDate; if (!m) continue;
            KDSaved *s = cache[p]; if (!s || ![s.date isEqual:m]) { s = [self read:p date:m]; if (s) cache[p] = s; } if (s) [out addObject:s];
        }
        NSSet *bg = [self working]; for (KDSaved *s in out) s.background = [bg containsObject:s.sessionId];
        [out sortUsingComparator:^NSComparisonResult(KDSaved *a, KDSaved *b) { return [b.date compare:a.date]; }]; return out;
    }
}
+ (NSString *)cleanName:(NSString *)n {
    n = [[[n componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet] componentsJoinedByString:@" "] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    return n.length > 200 ? [n substringToIndex:[n rangeOfComposedCharacterSequenceAtIndex:200].location] : n;
}
+ (NSString *)pathFor:(NSString *)sid {
    if (!sid.length) return nil; NSFileManager *fm = NSFileManager.defaultManager; NSString *root = KD_HOME @"/.claude/projects";
    for (NSString *d in [fm contentsOfDirectoryAtPath:root error:nil]) { NSString *p = [NSString stringWithFormat:@"%@/%@/%@.jsonl", root, d, sid]; if ([fm fileExistsAtPath:p]) return p; }
    return nil;
}
// Adds the same two records Claude Code adds. A Claude Code that has this chat open notices them after a while.
+ (NSString *)write:(NSString *)name to:(NSString *)sid {
    NSString *p = [self pathFor:sid]; if (!p) return @"The conversation's file is gone.";
    NSMutableData *d = [NSMutableData data]; int fd = open(p.fileSystemRepresentation, O_RDWR | O_APPEND | O_CLOEXEC); if (fd < 0) return @(strerror(errno));
    struct stat st; char last = '\n'; if (!fstat(fd, &st) && st.st_size) pread(fd, &last, 1, st.st_size - 1); if (last != '\n') [d appendBytes:"\n" length:1];
    for (NSDictionary *m in @[@{@"type": @"custom-title", @"customTitle": name, @"sessionId": sid}, @{@"type": @"agent-name", @"agentName": name, @"sessionId": sid}]) { [d appendData:[NSJSONSerialization dataWithJSONObject:m options:0 error:nil]]; [d appendBytes:"\n" length:1]; }
    ssize_t n = write(fd, d.bytes, d.length); NSString *e = n == (ssize_t)d.length ? nil : n < 0 ? @(strerror(errno)) : @"The disk is full.";
    if (!e && [self holdOn:sid excluding:NSSet.set pids:nil] == KDHoldNone) { struct timespec t[2] = {st.st_atimespec, st.st_mtimespec}; futimens(fd, t); }   // a new name shouldn't move the chat to the top
    close(fd); [cache removeObjectForKey:p]; return e;
}
+ (void)rename:(NSString *)sid to:(NSString *)name done:(void (^)(NSString *))done {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ NSString *e; @synchronized (self) { e = [self write:name to:sid]; } dispatch_async(dispatch_get_main_queue(), ^{ done(e); }); });
}
+ (void)list:(void (^)(NSArray<KDSaved *> *))done { dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ NSArray *a = [self scan]; dispatch_async(dispatch_get_main_queue(), ^{ done(a); }); }); }
+ (KDTranscript *)loadPath:(NSString *)path {
    KDTranscript *t = [KDTranscript new]; t.loading = YES; NSData *u = [@"\"type\":\"user\"" dataUsingEncoding:4], *a = [@"\"type\":\"assistant\"" dataUsingEncoding:4], *y = [@"\"type\":\"system\"" dataUsingEncoding:4];
    lines([NSData dataWithContentsOfFile:path options:NSDataReadingMappedIfSafe error:nil], ^(NSData *l, BOOL *stop) {
        NSRange r = NSMakeRange(0, l.length); if ([l rangeOfData:u options:0 range:r].location == NSNotFound && [l rangeOfData:a options:0 range:r].location == NSNotFound && [l rangeOfData:y options:0 range:r].location == NSNotFound) return;
        NSDictionary *m = [NSJSONSerialization JSONObjectWithData:l options:0 error:nil]; if ([m isKindOfClass:NSDictionary.class]) [t ingest:m];
    });
    [t endTurn:-1 at:nil]; t.loading = NO;
    for (KDItem *i in t.items) if (i.kind == KDKindTool && !i.result) i.result = @"(no result recorded)";
    return t;
}
#pragma mark Processes that hold a chat
static BOOL info(pid_t p, struct kinfo_proc *k) { int m[4] = {CTL_KERN, KERN_PROC, KERN_PROC_PID, p}; size_t n = sizeof *k; memset(k, 0, n); return p > 1 && !sysctl(m, 4, k, &n, NULL, 0) && n && k->kp_proc.p_pid == p; }
static NSString *arguments(pid_t p) {   // separated by zero bytes
    int m[3] = {CTL_KERN, KERN_PROCARGS2, p}; static size_t max; if (!max) { int a[2] = {CTL_KERN, KERN_ARGMAX}, v = 0; size_t z = sizeof v; max = !sysctl(a, 2, &v, &z, NULL, 0) && v > 0 ? v : 262144; }
    NSMutableData *d = [NSMutableData dataWithLength:max]; size_t n = max; if (sysctl(m, 3, d.mutableBytes, &n, NULL, 0) || n < 5) return @""; int argc = *(int *)d.bytes; const char *b = d.bytes; size_t i = 4, s; while (i < n && b[i]) i++; while (i < n && !b[i]) i++;
    for (s = i; argc > 0 && i < n; i++) if (!b[i]) argc--; return [[NSString alloc] initWithBytes:b + s length:i - s encoding:NSISOLatin1StringEncoding] ?: @"";   // without the environment that follows
}
static BOOL leftover(pid_t p, const struct kinfo_proc *k) {   // our own child here is one that was told to stop: running ones are excluded by id
    if (k->kp_eproc.e_ppid == getpid()) return YES; if (k->kp_eproc.e_ppid != 1) return NO; NSString *a = arguments(p); return [a containsString:@"claude"] && [a containsString:@"--input-format\0stream-json"] && [a containsString:@"--permission-prompt-tool\0stdio"];
}
+ (NSArray<NSDictionary *> *)sessions {
    NSString *d = KD_HOME @"/.claude/sessions"; NSMutableArray *o = [NSMutableArray array];
    for (NSString *f in [NSFileManager.defaultManager contentsOfDirectoryAtPath:d error:nil]) {
        NSData *x = [f.pathExtension isEqual:@"json"] ? [NSData dataWithContentsOfFile:[d stringByAppendingPathComponent:f]] : nil; NSDictionary *j = x ? [NSJSONSerialization JSONObjectWithData:x options:0 error:nil] : nil;
        if ([j isKindOfClass:NSDictionary.class] && named(j[@"sessionId"]) && [j[@"pid"] isKindOfClass:NSNumber.class] && kill([j[@"pid"] intValue], 0) == 0) [o addObject:j];
    }
    return o;
}
+ (KDHold)holdOn:(NSString *)sid excluding:(NSSet *)mine pids:(NSArray<NSNumber *> **)pids {
    NSMutableArray *old = [NSMutableArray array]; KDHold h = KDHoldNone; if (pids) *pids = old; if (!sid || [mine containsObject:sid]) return h;
    for (NSDictionary *j in [self sessions]) {
        pid_t p = [j[@"pid"] intValue]; struct kinfo_proc k; if (![j[@"sessionId"] isEqual:sid] || !info(p, &k) || ![arguments(p).lowercaseString containsString:@"claude"]) continue;   // the number may belong to another program by now
        if (!leftover(p, &k)) return KDHoldElsewhere; [old addObject:@(p)]; h = MAX(h, k.kp_eproc.e_ppid == 1 && [j[@"status"] isEqual:@"busy"] ? KDHoldWorking : KDHoldLeftover);
    }
    return h;
}
+ (NSSet *)working { NSMutableSet *o = [NSMutableSet set]; for (NSDictionary *j in [self sessions]) { pid_t p = [j[@"pid"] intValue]; struct kinfo_proc k; if ([j[@"status"] isEqual:@"busy"] && info(p, &k) && k.kp_eproc.e_ppid == 1 && leftover(p, &k)) [o addObject:j[@"sessionId"]]; } return o; }
+ (void)end:(NSArray<NSNumber *> *)pids done:(void (^)(BOOL))done {
    NSMutableDictionary<NSNumber *, NSNumber *> *left = [NSMutableDictionary dictionary]; struct kinfo_proc k;
    for (NSNumber *n in pids) if (info(n.intValue, &k) && leftover(n.intValue, &k)) left[n] = @(k.kp_proc.p_starttime.tv_sec);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        for (int i = 0; i < 130 && left.count; i++) {
            for (NSNumber *n in left.allKeys) { pid_t p = n.intValue; struct kinfo_proc k; if (!info(p, &k) || k.kp_proc.p_stat == SZOMB || k.kp_proc.p_starttime.tv_sec != left[n].longValue) { [left removeObjectForKey:n]; continue; } if (i % 50 == 0) kill(getpgid(p) == p ? -p : p, i < 100 ? SIGTERM : SIGKILL); }
            if (left.count) usleep(100000);
        }
        BOOL ok = !left.count; if (done) dispatch_async(dispatch_get_main_queue(), ^{ done(ok); });
    });
}
// Claude Code can hang while it exits: "idle", but a whole core busy. One without work for ten minutes is no use either.
extern int proc_pid_rusage(int pid, int flavor, void *buffer);   // libproc.h is not in the iOS SDK
static uint64_t cpu(pid_t p) { struct { uint8_t uuid[16]; uint64_t user, system, rest[32]; } r = {0}; return proc_pid_rusage(p, 0, &r) ? 0 : r.user + r.system; }   // in mach ticks
static BOOL spinning(pid_t p) { uint64_t c = cpu(p), t = mach_absolute_time(); usleep(1500000); uint64_t d = cpu(p); return c && d > c && (double)(d - c) / (mach_absolute_time() - t) > .4; }
+ (void)sweep:(BOOL (^)(pid_t))only {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        int m[4] = {CTL_KERN, KERN_PROC, KERN_PROC_UID, (int)getuid()}; size_t n = 0; if (sysctl(m, 4, NULL, &n, NULL, 0)) return; NSMutableData *d = [NSMutableData dataWithLength:n + 64 * sizeof(struct kinfo_proc)]; n = d.length; if (sysctl(m, 4, d.mutableBytes, &n, NULL, 0)) return;
        NSMutableDictionary *by = [NSMutableDictionary dictionary]; for (NSDictionary *j in [self sessions]) by[j[@"pid"]] = j; const struct kinfo_proc *k = d.bytes; NSMutableArray *o = [NSMutableArray array]; double now = NSDate.date.timeIntervalSince1970;
        for (size_t i = 0; i < n / sizeof *k; i++) {
            pid_t p = k[i].kp_proc.p_pid; if (k[i].kp_eproc.e_ppid != 1 || p == getpid() || !leftover(p, k + i) || (only && !only(p))) continue; NSDictionary *j = by[@(p)]; double t = [j[@"statusUpdatedAt"] isKindOfClass:NSNumber.class] ? [j[@"statusUpdatedAt"] doubleValue] / 1000 : now;
            if (j ? ![j[@"status"] isEqual:@"busy"] && (now - t > 600 || (now - t > 30 && spinning(p))) : now - k[i].kp_proc.p_starttime.tv_sec > 60) [o addObject:@(p)];
        }
        if (o.count) [self end:o done:nil];
    });
}
#pragma mark Copies
#define APART @"branches"
+ (void)keepApart:(NSString *)sid { if (!sid) return; NSMutableArray *a = [[NSUserDefaults.standardUserDefaults arrayForKey:APART] ?: @[] mutableCopy]; if (![a containsObject:sid]) [a addObject:sid]; [NSUserDefaults.standardUserDefaults setObject:a forKey:APART]; }
+ (NSArray<KDSaved *> *)group:(NSArray<KDSaved *> *)all {
    NSMutableSet *apart = [NSMutableSet setWithArray:[NSUserDefaults.standardUserDefaults arrayForKey:APART] ?: @[]]; NSMutableDictionary<NSString *, NSString *> *up = [NSMutableDictionary dictionary]; NSMutableDictionary<NSString *, KDSaved *> *by = [NSMutableDictionary dictionary]; for (KDSaved *s in all) by[s.sessionId] = s;
    for (KDSaved *s in all) if (s.forks.count && [s.title rangeOfString:@"\\(Branch( \\d+)?\\)$" options:NSRegularExpressionSearch].location != NSNotFound) { BOOL first = YES; for (NSString *f in s.forks) if ([by[f].title isEqual:s.title]) first = NO; if (first) [apart addObject:s.sessionId]; }   // made with /branch in the terminal
    NSString *(^root)(NSString *) = ^(NSString *x) { while (up[x]) x = up[x]; return x; }; void (^join)(NSString *, NSString *) = ^(NSString *a, NSString *b) { a = root(a); b = root(b); if (![a isEqual:b]) up[a] = b; };
    for (KDSaved *s in all) {
        if ([apart containsObject:s.sessionId]) continue; NSString *b = nil; for (NSString *f in s.forks) if ([apart containsObject:f] && (!b || by[f].forks.count > by[b].forks.count)) b = f;   // copies of a kept-apart copy belong to that one
        for (NSString *f in s.forks) if (!b || [f isEqual:b] || [by[f].forks containsObject:b]) join(s.sessionId, f);
    }
    NSMutableArray *o = [NSMutableArray array]; NSMutableDictionary<NSString *, NSMutableArray *> *more = [NSMutableDictionary dictionary];
    for (KDSaved *s in all) { NSString *r = root(s.sessionId); s.copies = nil; if (more[r]) [more[r] addObject:s]; else { more[r] = [NSMutableArray array]; [o addObject:s]; } }
    for (KDSaved *s in o) s.copies = more[root(s.sessionId)]; return o;
}
@end
