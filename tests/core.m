#import "../src/KDSession.h"
#import "../src/KDProcess.h"
#import "../src/KDStore.h"
#import "../src/KDTheme.h"
#import "../src/KDMarkdown.h"
static int fails; static void ok(BOOL c, NSString *n) { printf("%s %s\n", c ? "PASS" : "FAIL", n.UTF8String); if (!c) fails++; }
static void spin(BOOL (^until)(void), double t) { NSDate *e = [NSDate dateWithTimeIntervalSinceNow:t]; while (!until() && e.timeIntervalSinceNow > 0) [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.05]]; }
@interface T : NSObject <KDSessionDelegate> @property KDTranscript *t; @property BOOL ready, done, exited; @property int asks; @property NSString *file; @end
@implementation T
- (void)session:(KDSession *)s message:(NSDictionary *)m { [_t ingest:m]; if ([m[@"type"] isEqual:@"result"]) _done = YES; }
- (void)session:(KDSession *)s request:(NSDictionary *)r id:(NSString *)rid { _asks++; [s answer:rid response:@{@"behavior": @"allow", @"updatedInput": r[@"input"]}]; }
- (void)session:(KDSession *)s cancelledRequest:(NSString *)rid {}
- (void)sessionReady:(KDSession *)s { _ready = YES; }
- (void)session:(KDSession *)s exited:(int)c error:(NSString *)e { _exited = YES; printf("exit %d %s\n", c, e.UTF8String); }
@end
int main(int argc, char **argv) { @autoreleasepool {
    signal(SIGPIPE, SIG_IGN); NSString *mode = @(argv[1]), *work = @(argv[2]);
    if ([mode isEqual:@"local"]) {
        __block int rc = -9; __block NSString *out = nil;
        KDRun(@"pwd; echo err >&2; exit 3", work, nil, ^(int s, NSString *o) { rc = s; out = o; }); spin(^{ return (BOOL)(out != nil); }, 10);
        ok(rc == 3 && [out containsString:@"err"] && [out containsString:work.lastPathComponent], @"run: cwd, stderr, exit code");
        NSString *no = [work stringByAppendingPathComponent:@"none"], *plain = [work stringByAppendingPathComponent:@"plain"]; [@"x" writeToFile:plain atomically:YES encoding:4 error:nil];
        ok([KDFirstProgram(@[no, plain, @"/var/jb/bin/sh", @"/var/jb/usr/bin/zsh"]) isEqual:@"/var/jb/bin/sh"] && [KDFirstProgram(@[no, plain]) isEqual:no], @"claude: takes the first copy that can run");
        int m = -1; pid_t p = KDSpawnPty(@[@"/var/jb/bin/sh", @"-c", @"tty; stty size; echo ctty > /dev/tty; sleep 20"], work, 91, 33, &m); NSMutableData *d = [NSMutableData data]; char b[999]; ssize_t n;
        NSDate *e = [NSDate dateWithTimeIntervalSinceNow:4]; fcntl(m, F_SETFL, O_NONBLOCK); while (e.timeIntervalSinceNow > 0) { n = read(m, b, 999); if (n > 0) [d appendBytes:b length:n]; usleep(50000); }
        NSString *s = [[NSString alloc] initWithData:d encoding:4]; ok(p > 0 && [s containsString:@"33 91"], @"pty: size"); ok([s containsString:@"ctty\r\n"], @"pty: controlling terminal");
        write(m, "\x03", 1); int st = 0; for (int i = 0; i < 40 && waitpid(p, &st, WNOHANG) == 0; i++) { read(m, b, 999); usleep(50000); } ok(WIFSIGNALED(st) || WEXITSTATUS(st) == 130, @"pty: ctrl-C interrupts");
        CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent(); NSArray<KDSaved *> *a = [KDStore scan]; printf("scan %.2fs\n", CFAbsoluteTimeGetCurrent() - t0); for (KDSaved *x in a) printf("  %s | %s | %s\n", x.sessionId.UTF8String, x.title.UTF8String, x.cwd.UTF8String); ok(a.count >= 1, @"store: lists sessions");
        NSUInteger k = [a indexOfObjectPassingTest:^BOOL(KDSaved *x, NSUInteger i, BOOL *z) { return [x.sessionId hasPrefix:@"8e65f6f3"]; }];
        if (k != NSNotFound) { t0 = CFAbsoluteTimeGetCurrent(); KDTranscript *t = [KDStore loadPath:a[k].path]; NSMutableString *r = [NSMutableString string]; for (KDItem *i in t.items) [r appendFormat:@"%@\n\n", [i render].string]; printf("load+render %.2fs items %lu changes %lu\n%s\n", CFAbsoluteTimeGetCurrent() - t0, (unsigned long)t.items.count, (unsigned long)t.changes.count, [r substringToIndex:MIN(r.length, 3500)].UTF8String); ok(t.items.count > 20, @"store: loads history"); }
        NSString *sd = KD_HOME @"/.claude/sessions", *sf = [NSString stringWithFormat:@"%@/deck-test-%d.json", sd, getpid()]; [[NSString stringWithFormat:@"{\"pid\":%d,\"sessionId\":\"deck-test\"}", getpid()] writeToFile:sf atomically:YES encoding:4 error:nil];
        BOOL seen = [KDStore holdOn:@"deck-test" excluding:NSSet.set pids:nil] == KDHoldElsewhere, mine = [KDStore holdOn:@"deck-test" excluding:[NSSet setWithObject:@"deck-test"] pids:nil] != KDHoldNone; [NSFileManager.defaultManager removeItemAtPath:sf error:nil]; ok(seen && !mine && [KDStore holdOn:@"deck-test" excluding:NSSet.set pids:nil] == KDHoldNone, @"store: notices session open elsewhere");
        printf("%s\n", KDMarkdown(@"# T\n**b** `c` a*b*c 2 * 3 * 4\n| a | b |\n|---|:-:|\n| 1 | long |\n- x\n  1. y\n```c\nint *p;\n```\nhttps://a.b/c", KDText()).string.UTF8String);
    } else if ([mode isEqual:@"stop"]) {   // frozen processes ignore the polite signal; no message is sent
        T *t = [T new]; t.t = [KDTranscript new]; KDSession *s = [KDSession new]; s.delegate = t; s.cwd = work; s.model = @"haiku"; s.mode = @"default";
        pid_t (^start)(void) = ^{ t.ready = NO; [s start]; spin(^{ return t.ready; }, 30); return (pid_t)[[s valueForKey:@"_pid"] intValue]; }; BOOL (^gone)(pid_t) = ^BOOL(pid_t p) { return kill(p, 0) != 0; };
        pid_t p = start(); [s stop]; spin(^{ return gone(p); }, 4); ok(p > 1 && gone(p), @"stop: a normal process ends at once");
        pid_t q = start(); kill(q, SIGSTOP); [s stop]; spin(^{ return gone(q); }, 3); BOOL held = !gone(q); spin(^{ return gone(q); }, 12); ok(q > 1 && held && gone(q), @"stop: a stuck process is forced to end"); if (!gone(q)) kill(-q, SIGKILL);
    } else {
        T *t = [T new]; t.t = [KDTranscript new]; KDSession *s = [KDSession new]; s.delegate = t; s.cwd = work; s.model = @"haiku"; s.mode = @"default"; [s start];
        spin(^{ return t.ready; }, 20); ok(t.ready && [s.info[@"commands"] count] > 5, @"session: initialize"); 
        [[NSFileManager defaultManager] createFileAtPath:[work stringByAppendingPathComponent:@"r.txt"] contents:[@"one\ntwo\n" dataUsingEncoding:4] attributes:nil];
        NSString *u = [s sendContent:@"Read r.txt, then use Edit to change two to THREE. Then reply with just: ok"]; spin(^{ return (BOOL)(t.done || t.exited); }, 45);
        for (KDItem *i in t.t.items) printf("%s\n", [i render].string.UTF8String);
        NSString *(^f)(void) = ^{ return [NSString stringWithContentsOfFile:[work stringByAppendingPathComponent:@"r.txt"] encoding:4 error:nil]; };
        ok(t.done && t.asks >= 1 && [f() containsString:@"THREE"], @"session: permission and edit"); ok(t.t.changes.count == 1, @"transcript: records change");
        __block NSDictionary *rw; __block NSString *er; __block BOOL got = NO; [s control:@{@"subtype": @"rewind_files", @"user_message_id": u} done:^(NSDictionary *r, NSString *e) { rw = r; er = e; got = YES; }]; spin(^{ return got; }, 10);
        printf("rewind %s %s\n", rw.description.UTF8String, er.UTF8String); ok([f() isEqual:@"one\ntwo\n"], @"session: rewind restores file");
        NSString *sid = s.sessionId; [s stop]; ok(!s.running, @"session: stop"); t.done = NO; [s start]; [s sendContent:@"What word did you change two to? One word."]; spin(^{ return (BOOL)(t.done || t.exited); }, 40);
        printf("resumed: %s (%s)\n", t.t.lastText.UTF8String, [sid isEqual:s.sessionId] ? "same id" : "new id"); ok([t.t.lastText.uppercaseString containsString:@"THREE"], @"session: resume keeps context"); [s stop]; spin(^{ return NO; }, .5);
    }
    printf("%d failures\n", fails); return fails != 0; } }
