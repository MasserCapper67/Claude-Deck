#import "KDUpdate.h"
#import "KDTheme.h"
#import "KDProcess.h"
#import "KDVersions.h"
#import <dlfcn.h>
#import <fcntl.h>
NSNotificationName const KDUpdateChanged = @"KDUpdateChanged";
#define REGISTRY @"https://registry.npmjs.org/@anthropic-ai/claude-code-darwin-arm64/latest"
static NSString *ready, *failed, *latest, *have; static BOOL asking; static NSDate *asked;
static NSString *reopenFile(void) { return [@(KDVersionsDir()) stringByAppendingPathComponent:@"reopen.json"]; }
static int openNull(void) { return open("/dev/null", O_RDWR); }
@implementation KDUpdate
+ (NSString *)version { return @(KD_VERSION); }
+ (NSString *)ready { return ready; }
+ (NSString *)failed { return failed; }
+ (NSString *)claudeCode { return latest.length && have.length && KDVerCmp(latest.UTF8String, have.UTF8String) > 0 ? latest : nil; }
+ (void)installed:(NSString *)v { if (![v isKindOfClass:NSString.class] || [v isEqual:have]) return; have = v; [self changed]; }
+ (void)changed { [NSNotificationCenter.defaultCenter postNotificationName:KDUpdateChanged object:nil]; }
+ (NSString *)resources { static NSString *d; if (!d) { Dl_info i; d = dladdr((__bridge const void *)self, &i) ? @(i.dli_fname).stringByDeletingLastPathComponent : NSBundle.mainBundle.resourcePath; } return d; }
+ (NSString *)notes { return [[NSString stringWithContentsOfFile:[self.resources stringByAppendingPathComponent:@"notes.txt"] encoding:4 error:nil] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; }
+ (NSString *)welcome {
    NSUserDefaults *u = NSUserDefaults.standardUserDefaults; NSString *was = [u stringForKey:@"lastVersion"], *n = self.notes; if ([was isEqual:self.version]) return nil; [u setObject:self.version forKey:@"lastVersion"]; if (!n.length) return nil;
    return [NSString stringWithFormat:@"✻ Claude Deck %@\n%@", self.version, [@"· " stringByAppendingString:[n stringByReplacingOccurrencesOfString:@"\n" withString:@"\n· "]]];
}
+ (void)begin {
    latest = [NSUserDefaults.standardUserDefaults stringForKey:@"claudeLatest"]; asked = [NSUserDefaults.standardUserDefaults objectForKey:@"claudeAsked"]; if (![asked isKindOfClass:NSDate.class]) asked = nil;
    [self look]; [NSTimer scheduledTimerWithTimeInterval:10 repeats:YES block:^(NSTimer *t) { [self look]; }];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [self started]; });
}
+ (void)started { unlink([@(KDVersionsDir()) stringByAppendingPathComponent:@"starting"].fileSystemRepresentation); }
+ (void)look {
    char v[64]; NSString *r = KDNewest(KD_VERSION, 0, v, sizeof v) ? @(v) : nil, *f = KDNewest(r ? r.UTF8String : KD_VERSION, 1, v, sizeof v) ? @(v) : nil;
    BOOL same = (r == ready || [r isEqual:ready]) && (f == failed || [f isEqual:failed]); ready = r; failed = f; if (!same) [self changed];
    if (!asking && (!asked || -asked.timeIntervalSinceNow > 6 * 3600 || asked.timeIntervalSinceNow > 60)) [self askRegistry];
}
+ (void)askRegistry {   // only the public version number; nothing about this iPad is sent
#ifdef KD_TEST
    if (!getenv("KD_REGISTRY")) return; NSURL *u = [NSURL URLWithString:@(getenv("KD_REGISTRY"))];
#else
    NSURL *u = [NSURL URLWithString:REGISTRY];
#endif
    asking = YES; NSMutableURLRequest *q = [NSMutableURLRequest requestWithURL:u cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:20]; [q setValue:@"version-check" forHTTPHeaderField:@"User-Agent"]; [q setValue:@"en" forHTTPHeaderField:@"Accept-Language"];
    [[[NSURLSession sessionWithConfiguration:NSURLSessionConfiguration.ephemeralSessionConfiguration] dataTaskWithRequest:q completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
        NSDictionary *j = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil; NSString *v = [j isKindOfClass:NSDictionary.class] ? j[@"version"] : nil; BOOL ok = [v isKindOfClass:NSString.class] && v.length < 24 && [v rangeOfString:@"^[0-9]+\\.[0-9]+\\.[0-9]+$" options:NSRegularExpressionSearch].length;
        dispatch_async(dispatch_get_main_queue(), ^{
            asking = NO; asked = ok ? NSDate.date : [NSDate dateWithTimeIntervalSinceNow:-5.75 * 3600];   // offline: again in a quarter of an hour
            if (!ok) return; NSUserDefaults *u = NSUserDefaults.standardUserDefaults; [u setObject:asked forKey:@"claudeAsked"]; [u setObject:v forKey:@"claudeLatest"]; if (![v isEqual:latest]) { latest = v; [self changed]; }
        });
    }] resume];
}
+ (void)restart:(NSArray<NSDictionary *> *)chats {
    [NSFileManager.defaultManager createDirectoryAtPath:@(KDVersionsDir()) withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions: @0755} error:nil];
    NSData *d = [NSJSONSerialization dataWithJSONObject:@{@"at": @(NSDate.date.timeIntervalSince1970), @"from": self.version, @"chats": chats} options:0 error:nil]; [NSFileManager.defaultManager createFileAtPath:reopenFile() contents:d attributes:@{NSFilePosixPermissions: @0600}];
    [self started]; [NSUserDefaults.standardUserDefaults synchronize];
#ifdef KD_TEST
    NSString *open = @(getenv("KD_OPEN") ?: "true");
#else
    NSString *open = @"/var/jb/usr/bin/uiopen --bundleid local.claudedeck";
#endif
    // Its own process group, so it outlives the app. It waits until the app is really gone; iOS sometimes refuses the first try.
    int n = openNull(); NSString *sh = [NSString stringWithFormat:@"i=0; while kill -0 %d 2>/dev/null && [ $i -lt 100 ]; do sleep .1; i=$((i+1)); done; sleep .5; for i in 1 2 3; do %@ && exit; sleep 1; done", getpid(), open];
    KDSpawn(@[@"/var/jb/bin/sh", @"-c", sh], nil, nil, n, n, n); if (n >= 0) close(n);
#ifndef KD_TEST
    _exit(0);
#endif
}
+ (NSArray<NSDictionary *> *)chatsToReopen {
    NSData *d = [NSData dataWithContentsOfFile:reopenFile()]; if (!d) return nil; [NSFileManager.defaultManager removeItemAtPath:reopenFile() error:nil];   // first, so a chat that crashes the app isn't opened again and again
    NSDictionary *j = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil]; if (![j isKindOfClass:NSDictionary.class] || ![j[@"chats"] isKindOfClass:NSArray.class]) return nil;
    double age = NSDate.date.timeIntervalSince1970 - [j[@"at"] doubleValue]; return age >= 0 && age < 180 ? j[@"chats"] : nil;
}
@end
