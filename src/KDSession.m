#import "KDSession.h"
#import "KDProcess.h"
#import "KDTheme.h"
#import "KDModels.h"
#import <signal.h>
#import <sys/wait.h>
#import <fcntl.h>
@implementation KDSession {
    pid_t _pid; int _in; NSUInteger _gen, _reqs; dispatch_queue_t _writer;
    NSMutableDictionary<NSString *, void (^)(NSDictionary *, NSString *)> *_pending;
}
static NSMutableSet<NSNumber *> *alive;   // processes not reaped yet, so their ids can't have been reused
+ (void)initialize { if (self == KDSession.class) alive = [NSMutableSet set]; }
// What Claude can't know by itself: how the app shows files.
static NSString *const KDAbout = @"You are running inside Claude Deck, an iPad app for Claude Code. In your answers, the path of an existing file or folder in backticks becomes a link that opens it in the app's Files section. When you made a file that the user should look at, or they ask where a file is, put its full path alone in a code block, one path per line: the app shows a \"show in Files\" button below it. Then there is no need to explain how to find the file. If git can't push because nobody is signed in to GitHub, the user can sign in under Control panel > GitHub.";
- (instancetype)init {
    if ((self = [super init])) { _in = -1; _pending = [NSMutableDictionary dictionary]; _writer = dispatch_queue_create("claudedeck.stdin", DISPATCH_QUEUE_SERIAL); }
    return self;
}
- (void)dealloc { [self stop]; }
// Always sent together: a change of effortLevel alone turns ultracode off. Ultracode needs workflows, which are off by default;
// null takes our override away again, so the user's own settings decide.
- (NSDictionary *)effortSettings {
    NSMutableDictionary *d = [@{@"ultracode": @(_ultracode), @"enableWorkflows": _ultracode ? @YES : NSNull.null} mutableCopy]; if (_effort.length) d[@"effortLevel"] = _effort; return d;
}
- (void)start {
    if (_running) return;
    if (![NSFileManager.defaultManager isExecutableFileAtPath:KD_CLAUDE]) { [_delegate session:self exited:127 error:@"Claude Code isn't installed on this device. Open Setup in the sidebar to get it."]; return; }
    NSMutableDictionary *env = [@{@"CLAUDE_CODE_ENABLE_SDK_FILE_CHECKPOINTING": @"1"} mutableCopy];
    if ([KDModels isOther:_model]) {   // address and key together or not at all: with the address alone, Claude Code would send the Claude sign-in there
        NSDictionary *p = [KDModels environmentOf:_model]; if (!p) { [_delegate session:self exited:1 error:@"This model isn't set up any more. Tap the model button to choose another one or to add it again."]; return; } [env addEntriesFromDictionary:p];
    }
    int i[2], o[2], e[2];
    if (pipe(i)) return; if (pipe(o)) { close(i[0]); close(i[1]); return; } if (pipe(e)) { close(i[0]); close(i[1]); close(o[0]); close(o[1]); return; }
    NSMutableArray *a = [@[KD_CLAUDE, @"-p", @"--input-format", @"stream-json", @"--output-format", @"stream-json", @"--verbose",
                           @"--include-partial-messages", @"--permission-prompt-tool", @"stdio", @"--append-system-prompt", KDAbout] mutableCopy];
    if (_model.length) [a addObjectsFromArray:@[@"--model", [KDModels modelOf:_model]]];
    if (_effort.length) [a addObjectsFromArray:@[@"--effort", _effort]];
    if (_allowBypass) [a addObject:@"--allow-dangerously-skip-permissions"];
    [a addObjectsFromArray:@[@"--permission-mode", _mode ?: @"default"]];
    if (_resume && _sessionId) { [a addObjectsFromArray:@[@"--resume", _sessionId]]; if (_fork) [a addObject:@"--fork-session"]; }
    pid_t pid = KDSpawn(a, _cwd, env, i[0], o[1], e[1]);
    close(i[0]); close(o[1]); close(e[1]);
    if (pid < 0) { close(i[1]); close(o[0]); close(e[0]); [_delegate session:self exited:-pid error:@(strerror(-pid))]; return; }
    @synchronized (alive) { [alive addObject:@(pid)]; }
    _pid = pid; _in = i[1]; _running = YES; NSUInteger gen = ++_gen;
    int ofd = o[0], efd = e[0];
    __block NSString *errText = @"";
    dispatch_group_t g = dispatch_group_create(); __weak typeof(self) w = self;
    dispatch_group_async(g, dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSMutableData *d = [NSMutableData data]; char b[4096]; ssize_t n;
        while ((n = read(efd, b, sizeof b)) > 0 || (n < 0 && errno == EINTR)) if (n > 0 && d.length < 65536) [d appendBytes:b length:n];
        close(efd); errText = [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] ?: @"";
    });
    dispatch_group_async(g, dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSMutableData *buf = [NSMutableData data]; char *b = malloc(65536); ssize_t n;
        while ((n = read(ofd, b, 65536)) > 0 || (n < 0 && errno == EINTR)) {
            if (n <= 0) continue;
            [buf appendBytes:b length:n];
            if (!memchr(b, '\n', n)) continue;
            NSMutableArray *msgs = [NSMutableArray array]; const char *base = buf.bytes; NSUInteger start = 0, len = buf.length; const char *nl;
            while (start < len && (nl = memchr(base + start, '\n', len - start))) @autoreleasepool {
                NSUInteger end = nl - base;
                id m = end > start ? [NSJSONSerialization JSONObjectWithData:[buf subdataWithRange:NSMakeRange(start, end - start)] options:0 error:nil] : nil;
                if ([m isKindOfClass:NSDictionary.class]) [msgs addObject:m];
                start = end + 1;
            }
            [buf replaceBytesInRange:NSMakeRange(0, start) withBytes:NULL length:0];
            dispatch_async(dispatch_get_main_queue(), ^{ for (NSDictionary *m in msgs) [w handle:m gen:gen]; });
        }
        free(b); close(ofd);
    });
    dispatch_group_notify(g, dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        siginfo_t si; while (waitid(P_PID, pid, &si, WEXITED | WNOWAIT) < 0 && errno == EINTR);
        int st = 0; @synchronized (alive) { waitpid(pid, &st, WNOHANG); [alive removeObject:@(pid)]; }
        int rc = WIFEXITED(st) ? WEXITSTATUS(st) : 128 + WTERMSIG(st);
        dispatch_async(dispatch_get_main_queue(), ^{ [w ended:rc err:errText gen:gen]; });
    });
    [self control:@{@"subtype": @"initialize"} done:^(NSDictionary *r, NSString *err) {
        typeof(self) s = w; if (!s || !r) return; s->_info = r; [s.delegate sessionReady:s];
    }];
    if (_ultracode) [self control:@{@"subtype": @"apply_flag_settings", @"settings": self.effortSettings} done:^(NSDictionary *r, NSString *err) {}];
}
- (void)closeInput { int fd = _in; _in = -1; if (fd >= 0) dispatch_async(_writer, ^{ close(fd); }); }
- (void)failPending { NSArray *all = _pending.allValues; [_pending removeAllObjects]; for (void (^b)(NSDictionary *, NSString *) in all) b(nil, @"Session ended"); }
- (void)ended:(int)rc err:(NSString *)err gen:(NSUInteger)gen {
    if (gen != _gen) return;
    _running = NO; _pid = 0; [self closeInput]; [self failPending];
    [_delegate session:self exited:rc error:err];
}
- (void)stop {
    if (!_running) return;
    _gen++; _running = NO; pid_t p = _pid; _pid = 0; [self closeInput]; [self failPending];
    kill(-p, SIGTERM);   // our own process group only; the reader above reaps it
    // Claude Code can hang while it exits, using a whole core. Ask again, then insist.
    for (NSNumber *s in @[@5, @10]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, s.intValue * NSEC_PER_SEC), dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ @synchronized (alive) { if ([alive containsObject:@(p)]) kill(-p, s.intValue == 5 ? SIGTERM : SIGKILL); } });
}
- (void)write:(NSDictionary *)o {
    NSMutableData *d = [[NSJSONSerialization dataWithJSONObject:o options:0 error:nil] mutableCopy]; if (!d || _in < 0) return;
    [d appendBytes:"\n" length:1]; int fd = _in;
    dispatch_async(_writer, ^{ const char *p = d.bytes; size_t l = d.length; while (l) { ssize_t n = write(fd, p, l); if (n < 0) { if (errno == EINTR) continue; break; } p += n; l -= n; } });
}
- (void)handle:(NSDictionary *)m gen:(NSUInteger)gen {
    if (gen != _gen) return;
    NSString *t = m[@"type"];
    if ([t isEqual:@"control_response"]) {
        NSDictionary *r = m[@"response"]; NSString *rid = r[@"request_id"]; if (!rid) return;
        void (^b)(NSDictionary *, NSString *) = _pending[rid]; [_pending removeObjectForKey:rid]; if (!b) return;
        if ([r[@"subtype"] isEqual:@"success"]) b([r[@"response"] isKindOfClass:NSDictionary.class] ? r[@"response"] : @{}, nil);
        else b(nil, [r[@"error"] description] ?: @"Unknown error");
    } else if ([t isEqual:@"control_request"]) [_delegate session:self request:m[@"request"] id:m[@"request_id"]];
    else if ([t isEqual:@"control_cancel_request"]) [_delegate session:self cancelledRequest:m[@"request_id"]];
    else {
        if ([t isEqual:@"system"] && [m[@"subtype"] isEqual:@"init"] && m[@"session_id"]) { self.sessionId = m[@"session_id"]; self.resume = YES; self.fork = NO; }
        [_delegate session:self message:m];
    }
}
- (NSString *)sendContent:(id)c {
    NSString *u = NSUUID.UUID.UUIDString.lowercaseString;
    [self write:@{@"type": @"user", @"uuid": u, @"message": @{@"role": @"user", @"content": c}}]; return u;
}
- (void)control:(NSDictionary *)r done:(void (^)(NSDictionary *, NSString *))done {
    if (!_running) { if (done) done(nil, _why ?: @"Session is not running"); return; }
    NSString *rid = [NSString stringWithFormat:@"cd-%lu", (unsigned long)++_reqs]; _pending[rid] = done ?: ^(NSDictionary *a, NSString *b) {};
    [self write:@{@"type": @"control_request", @"request_id": rid, @"request": r}];
}
- (void)answer:(NSString *)rid response:(NSDictionary *)resp {
    [self write:@{@"type": @"control_response", @"response": resp ? @{@"subtype": @"success", @"request_id": rid, @"response": resp} : @{@"subtype": @"error", @"request_id": rid, @"error": @"Not supported by this app"}}];
}
@end
