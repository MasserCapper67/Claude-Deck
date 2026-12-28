#import "KDSetup.h"
#import "KDTheme.h"
#import "KDRoot.h"
#import "KDChatVC.h"
#import "KDProcess.h"
#import "KDClawd.h"
#import <sys/sysctl.h>
#import <sys/mount.h>
#import <signal.h>
#define CCFORIOS @"com.andi.claude-code-native"
#define OWNGOAL @"wiki.qaq.claude"
#define SOURCE @"https://reallyitsandi.com/repo/"
NSNotificationName const KDSetupChanged = @"KDSetupChanged";
@implementation KDCheck @end
static KDCheck *check(KDLevel l, NSString *t, NSString *d) { KDCheck *c = [KDCheck new]; c.level = l; c.title = t; c.detail = d; return c; }

@implementation KDDevice
+ (NSInteger)chipFor:(uint32_t)f {   // hw.cpufamily, see mach/machine.h
    switch (f) { case 0: return 0; case 0x37a09642: return 7; case 0x2c91a47e: return 8; case 0x92fb37c8: return 9; case 0x67ceee93: return 10; case 0xe81e7ef6: return 11; case 0x07d34b9f: return 12; case 0x462504d2: return 13; case 0x1b588bb3: return 14; default: return 15; }
}
+ (instancetype)current {
    KDDevice *d = [self new]; char hw[64] = ""; size_t z = sizeof hw; sysctlbyname("hw.machine", hw, &z, NULL, 0); d.model = @(hw); d.system = UIDevice.currentDevice.systemVersion;
    uint32_t f = 0; z = sizeof f; if (sysctlbyname("hw.cpufamily", &f, &z, NULL, 0)) f = 0; d.chip = [self chipFor:f];
    NSFileManager *fm = NSFileManager.defaultManager; d.jailbreak = [fm isExecutableFileAtPath:@"/var/jb/bin/sh"]; NSMutableArray *m = [NSMutableArray array];
    for (NSArray *t in @[@[@"/var/jb/usr/bin/zsh", @"zsh"], @[@"/var/jb/usr/bin/uiopen", @"uikittools"]]) if (![fm isExecutableFileAtPath:t[0]]) [m addObject:t[1]]; d.missing = m;
    struct statfs s; d.freeGB = statfs(d.jailbreak ? "/var/jb/usr" : "/private/var", &s) ? 0 : (double)s.f_bavail * s.f_bsize / 1e9; return d;
}
- (BOOL)before:(NSString *)v { return [_system compare:v options:NSNumericSearch] == NSOrderedAscending; }
- (NSString *)chipName { return !_chip ? @"unknown chip" : _chip > 14 ? @"A15 or newer" : _chip == 14 ? @"A14 or M1" : [NSString stringWithFormat:@"A%ld", (long)_chip]; }
- (NSArray<KDCheck *> *)checks {
    BOOL old = [self before:@"15.0"]; NSMutableArray *a = [NSMutableArray array];
    [a addObject:check(old ? KDLevelBad : KDLevelOK, [NSString stringWithFormat:@"%@ · iOS %@ · %@", _model, _system, self.chipName], old ? @"Claude Deck needs iOS or iPadOS 15 or later." : nil)];
    [a addObject:check(_jailbreak ? KDLevelOK : KDLevelBad, _jailbreak ? @"Rootless jailbreak" : @"No rootless jailbreak found", _jailbreak ? nil : @"Nothing is at /var/jb. If you restarted the device, activate the jailbreak and open Claude Deck again.")];
    if (_jailbreak) [a addObject:check(_missing.count ? KDLevelBad : KDLevelOK, _missing.count ? [@"Missing: " stringByAppendingString:[_missing componentsJoinedByString:@", "]] : @"Tools: zsh, uikittools", _missing.count ? @"Install this in Sileo, then come back." : nil)];
    [a addObject:check(_freeGB < 1 ? KDLevelNote : KDLevelOK, [NSString stringWithFormat:@"%.1f GB free", _freeGB], _freeGB < 1 ? @"Claude Code needs up to 1 GB while it installs." : nil)]; return a;
}
- (BOOL)usable { for (KDCheck *c in self.checks) if (c.level == KDLevelBad) return NO; return YES; }
- (KDCheck *)verdictFor:(NSString *)p {
    BOOL cc = [p isEqual:CCFORIOS]; NSMutableArray *n = [NSMutableArray array];
    if (cc && _chip && _chip < 12) return check(KDLevelBad, @"Doesn't support this device", @"It needs an A12 chip or newer.");
    if ([self before:@"15.6"]) [n addObject:@"The one iPad tried with a version this old (iPadOS 15.3.1) needed extra fixes that this package doesn't have, so it may not start."];
    if (cc && _chip == 12) [n addObject:@"The project calls A12 support experimental."];
    if (!cc && _chip && _chip < 13) [n addObject:@"Chips older than A13 lack some instructions it uses. It works around them, which is slower."];
    return n.count ? check(KDLevelNote, @"May have problems on this device", [n componentsJoinedByString:@" "]) : check(KDLevelOK, @"No known problems on this kind of device", nil);
}
@end

@implementation KDSetup { NSTimer *_timer; BOOL _looking, _again, _opening; NSString *_seen; NSDate *_failed, *_asked; }
+ (instancetype)shared { static KDSetup *s; if (!s) { s = [self new]; [NSNotificationCenter.defaultCenter addObserver:s selector:@selector(active) name:UIApplicationDidBecomeActiveNotification object:nil]; } return s; }
- (BOOL)installed { return [NSFileManager.defaultManager isExecutableFileAtPath:KD_CLAUDE]; }
- (BOOL)needed { return !self.installed || ![NSUserDefaults.standardUserDefaults boolForKey:@"setupDone"]; }
- (void)begin {
    if (!self.needed) return; if (!self.installed) { [self set:KDStageMissing problem:nil]; [KDRoot.shared show:@"setup"]; return; }
    _opening = YES; [self look];   // installed before Claude Deck was, or by hand: only ask if it isn't signed in
}
- (void)active { if (_watching || _signingIn) [self look]; }
- (void)setWatching:(BOOL)w { _watching = w; [self schedule]; if (w) [self look]; }
- (void)schedule { BOOL on = (_watching || _signingIn) && _stage != KDStageReady; if (on == (_timer != nil)) return; [_timer invalidate]; __weak typeof(self) w = self; _timer = on ? [NSTimer scheduledTimerWithTimeInterval:3 repeats:YES block:^(NSTimer *t) { [w tick]; }] : nil; }
- (void)lookAgain { _seen = nil; [self look]; }
- (void)tick {   // only a file check, unless there is a reason to start Claude Code
    if (_signingIn && -_asked.timeIntervalSinceNow > 600) { _signingIn = NO; [self schedule]; [NSNotificationCenter.defaultCenter postNotificationName:KDSetupChanged object:nil]; }   // given up on, and each look costs a second of processor time
    if (!self.installed || _stage == KDStageMissing || _stage == KDStageUnknown || (_stage == KDStageBroken && -_failed.timeIntervalSinceNow > 15) || (_stage == KDStageSignedOut && _signingIn)) [self look];
}
- (void)look {
    if (_looking) { _again = YES; return; } if (!self.installed) { _seen = nil; [self set:KDStageMissing problem:nil]; return; }
    _looking = YES; NSString *p = KD_CLAUDE, *q = KDQuote(p); __weak typeof(self) w = self; if ([_seen isEqual:p]) { [self askLogin:q]; return; }
    [self run:[q stringByAppendingString:@" --version 2>&1"] done:^(int rc, NSString *o) {
        typeof(self) s = w; NSRange r = [o rangeOfString:@"[0-9]+\\.[0-9]+\\.[0-9]+" options:NSRegularExpressionSearch]; NSString *t = [o stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; if (t.length > 600) t = [t substringFromIndex:t.length - 600];
        if (!rc && r.length) { s->_seen = p; s->_version = [o substringWithRange:r]; [s askLogin:q]; return; }
        s->_failed = NSDate.date; [s looked:KDStageBroken problem:[NSString stringWithFormat:@"%@ stopped with code %d.%@", KDShortPath(p), rc, t.length ? [@"\n" stringByAppendingString:t] : @""]];
    }];
}
- (void)askLogin:(NSString *)q {   // prints JSON and doesn't send a message
    __weak typeof(self) w = self; [self run:[q stringByAppendingString:@" auth status 2>/dev/null"] done:^(int rc, NSString *o) {
        NSRange a = [o rangeOfString:@"{"], b = [o rangeOfString:@"}" options:NSBackwardsSearch]; id j = a.length && b.length && b.location > a.location ? [NSJSONSerialization JSONObjectWithData:[[o substringWithRange:NSMakeRange(a.location, b.location - a.location + 1)] dataUsingEncoding:4] options:0 error:nil] : nil;
        id v = [j isKindOfClass:NSDictionary.class] ? j[@"loggedIn"] : nil; [w looked:([v isKindOfClass:NSNumber.class] ? [v boolValue] : !rc) ? KDStageReady : KDStageSignedOut problem:nil];
    }];
}
- (void)run:(NSString *)c done:(void (^)(int, NSString *))d {   // gives up after 30 seconds
    __block BOOL over = NO; pid_t p = KDRun(c, KD_HOME, nil, ^(int rc, NSString *o) { over = YES; d(rc, o ?: @""); }); if (p > 1) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 30 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ if (!over) kill(-p, SIGKILL); });
}
- (void)looked:(KDStage)st problem:(NSString *)p { _looking = NO; BOOL again = _again; _again = NO; [self set:st problem:p]; if (again && _stage != KDStageReady) [self look]; }
- (void)set:(KDStage)st problem:(NSString *)p {
    BOOL same = st == _stage && (p == _problem || [p isEqual:_problem]), open = _opening, in = _signingIn; _stage = st; _problem = [p copy]; _opening = NO; if (st == KDStageReady) { [NSUserDefaults.standardUserDefaults setBool:YES forKey:@"setupDone"]; _signingIn = NO; } [self schedule];
    if (!same) [NSNotificationCenter.defaultCenter postNotificationName:KDSetupChanged object:nil];
    if (st == KDStageReady && in) { [self finish]; KDToast(KDRoot.shared.view, @"Signed in"); } else if (st != KDStageReady && open) [KDRoot.shared show:@"setup"];
}
- (void)signIn { _signingIn = YES; _asked = NSDate.date; [self schedule]; [KDRoot.shared terminal:[KDQuote(KD_CLAUDE) stringByAppendingString:@" auth login"] cwd:KD_HOME]; }
- (void)finish { [KDRoot.shared show:@"chat"]; [KDRoot.shared.chat ensureStarted]; }
@end

@implementation KDSetupVC { UIScrollView *_scroll; UIStackView *_body; KDClawdHeader *_head; }
- (void)viewDidLoad {
    [super viewDidLoad]; self.title = @"Setup"; self.view.backgroundColor = KDBg(); if (!_open) _open = ^(NSString *u, void (^d)(BOOL)) { [UIApplication.sharedApplication openURL:[NSURL URLWithString:u] options:@{} completionHandler:d]; };
    _scroll = [UIScrollView new]; _scroll.alwaysBounceVertical = YES; _body = [UIStackView new]; _body.axis = UILayoutConstraintAxisVertical; _body.spacing = 8; _scroll.translatesAutoresizingMaskIntoConstraints = _body.translatesAutoresizingMaskIntoConstraints = NO; [self.view addSubview:_scroll]; [_scroll addSubview:_body];
    UILayoutGuide *g = self.view.safeAreaLayoutGuide, *c = _scroll.contentLayoutGuide; NSLayoutConstraint *full = [_body.widthAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.widthAnchor constant:-36]; full.priority = 900;
    [NSLayoutConstraint activateConstraints:@[[_scroll.topAnchor constraintEqualToAnchor:g.topAnchor], [_scroll.leadingAnchor constraintEqualToAnchor:g.leadingAnchor], [_scroll.trailingAnchor constraintEqualToAnchor:g.trailingAnchor], [_scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_body.topAnchor constraintEqualToAnchor:c.topAnchor constant:16], [_body.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:18], [_body.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-18], [_body.bottomAnchor constraintEqualToAnchor:c.bottomAnchor constant:-40], full, [_body.widthAnchor constraintLessThanOrEqualToConstant:760]]];
    _head = [KDClawdHeader new]; _head.text = @"Welcome to Claude Deck\nThree steps to get going\n"; self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(again)];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(draw) name:KDSetupChanged object:nil]; [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(back) name:UIApplicationDidBecomeActiveNotification object:nil];
}
- (void)viewWillAppear:(BOOL)a { [super viewWillAppear:a]; [self measure]; [self draw]; KDSetup.shared.watching = YES; }
- (void)viewDidDisappear:(BOOL)a { [super viewDidDisappear:a]; KDSetup.shared.watching = NO; }
- (void)measure {
#ifdef KD_TEST
    if (_device) return;
#endif
    _device = KDDevice.current;
}
- (void)back { if (self.view.window) { [self measure]; [self draw]; } }
- (void)again { [self measure]; [self draw]; [KDSetup.shared lookAgain]; }
- (UILabel *)label:(NSString *)t color:(UIColor *)c bold:(BOOL)b { UILabel *l = [UILabel new]; l.numberOfLines = 0; l.attributedText = b ? KDStrB(t, c) : KDStr(t, c); return l; }
- (void)gap:(UIView *)v { if (_body.arrangedSubviews.lastObject) [_body setCustomSpacing:22 afterView:_body.arrangedSubviews.lastObject]; [_body addArrangedSubview:v]; }
- (UIView *)line:(KDCheck *)k {   // not a stack view: that would keep the mark and the text at the same width, and squeeze the whole page
    UIColor *c = k.level == KDLevelOK ? KDGreen() : k.level == KDLevelNote ? KDYellow() : KDRed(); UILabel *m = [self label:k.level == KDLevelOK ? @"✔" : k.level == KDLevelNote ? @"!" : @"✗" color:c bold:YES]; m.textAlignment = NSTextAlignmentCenter; m.isAccessibilityElement = NO;
    UIStackView *t = [[UIStackView alloc] initWithArrangedSubviews:@[[self label:k.title color:k.level == KDLevelOK ? KDText() : c bold:NO]]]; t.axis = UILayoutConstraintAxisVertical; t.spacing = 2; if (k.detail) [t addArrangedSubview:[self label:k.detail color:KDDim() bold:NO]];
    UIView *r = [UIView new]; for (UIView *v in @[m, t]) { v.translatesAutoresizingMaskIntoConstraints = NO; [r addSubview:v]; }
    [NSLayoutConstraint activateConstraints:@[[m.leadingAnchor constraintEqualToAnchor:r.leadingAnchor], [m.topAnchor constraintEqualToAnchor:r.topAnchor], [m.widthAnchor constraintEqualToConstant:18], [t.leadingAnchor constraintEqualToAnchor:m.trailingAnchor constant:8], [t.trailingAnchor constraintEqualToAnchor:r.trailingAnchor], [t.topAnchor constraintEqualToAnchor:r.topAnchor], [t.bottomAnchor constraintEqualToAnchor:r.bottomAnchor]]]; return r;
}
- (UIStackView *)buttons:(NSArray<UIButton *> *)b { UIStackView *s = [[UIStackView alloc] initWithArrangedSubviews:b]; s.spacing = 8; if (self.view.bounds.size.width < 500 && b.count > 1) s.axis = UILayoutConstraintAxisVertical; [s addArrangedSubview:[UIView new]]; return s; }
- (void)go:(NSString *)u or:(NSString *)help { __weak typeof(self) w = self; _open(u, ^(BOOL ok) { if (!ok) KDAlert(w, @"Couldn't open it", help); }); }
- (UIView *)card:(NSString *)name text:(NSString *)t package:(NSString *)p buttons:(NSArray<UIButton *> *)b {
    KDCheck *v = [_device verdictFor:p]; UIStackView *s = [[UIStackView alloc] initWithArrangedSubviews:@[[self label:name color:KDText() bold:YES], [self label:t color:KDDim() bold:NO], [self line:v]]]; s.axis = UILayoutConstraintAxisVertical; s.spacing = 8; if (v.level != KDLevelBad) [s addArrangedSubview:[self buttons:b]];
    s.layoutMarginsRelativeArrangement = YES; s.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(12, 14, 12, 14); s.backgroundColor = KDPanel(); s.layer.borderColor = KDLine().CGColor; s.layer.borderWidth = 1; s.layer.cornerRadius = 6; return s;
}
- (void)draw {
    if (!self.isViewLoaded) return; for (UIView *v in _body.arrangedSubviews) { [_body removeArrangedSubview:v]; if (v != _head) [v removeFromSuperview]; } [_body addArrangedSubview:_head]; KDSetup *s = KDSetup.shared; __weak typeof(self) w = self; BOOL usable = _device.usable, found = s.stage >= KDStageSignedOut;
    [self gap:[self label:@"1  This device" color:KDOrange() bold:YES]]; for (KDCheck *c in _device.checks) [_body addArrangedSubview:[self line:c]];
    [self gap:[self label:@"2  Claude Code" color:usable || found ? KDOrange() : KDDim() bold:YES]];
    if (found) [_body addArrangedSubview:[self line:check(KDLevelOK, [NSString stringWithFormat:@"Claude Code %@", s.version ?: @""], KDShortPath(KD_CLAUDE))]];
    else if (!usable) [_body addArrangedSubview:[self label:@"First sort out what is marked ✗ above." color:KDDim() bold:NO]];
    else if (s.stage == KDStageUnknown) [_body addArrangedSubview:[self label:@"Looking for Claude Code…" color:KDDim() bold:NO]];
    else {
        if (s.stage == KDStageBroken) [_body addArrangedSubview:[self line:check(KDLevelBad, @"Claude Code is installed, but it doesn't start", s.problem)]];
        [_body addArrangedSubview:[self label:@"Anthropic doesn't make Claude Code for iPhone or iPad. These two separate projects install a changed version that runs here. Neither is made or approved by Anthropic, or part of Claude Deck. Install only one." color:KDDim() bold:NO]];
        [_body addArrangedSubview:[self card:@"CCForiOS" text:@"A Sileo source. Add it, then install “Claude Code (native)”. It downloads Claude Code while installing and shows updates in Sileo." package:CCFORIOS buttons:@[
            KDButton(@"1. Add the source", KDOrange(), ^{ [w go:@"sileo://source/" SOURCE or:@"Add this source in Sileo by hand:\n" SOURCE]; }), KDButton(@"2. Open the package", KDOrange(), ^{ [w go:@"sileo://package/" CCFORIOS or:@"Search for “Claude Code (native)” in Sileo."]; })]]];
        [_body addArrangedSubview:[self card:@"owngoal-dev/claude" text:@"A file on GitHub. Download the one ending in “iphoneos-arm64.deb”, then open it with Sileo. For updates, do the same again." package:OWNGOAL buttons:@[KDButton(@"Open the download page", KDOrange(), ^{ [w go:@"https://github.com/owngoal-dev/claude/releases/latest" or:@"Open this page in Safari:\ngithub.com/owngoal-dev/claude/releases"]; })]]];
        [_body addArrangedSubview:[self label:s.stage == KDStageBroken ? @"✻ Trying again every few seconds…" : @"✻ Waiting for Claude Code. This page notices when it's installed." color:KDDim() bold:NO]];
    }
    [self gap:[self label:@"3  Sign in" color:found ? KDOrange() : KDDim() bold:YES]];
    if (s.stage == KDStageReady) { [_body addArrangedSubview:[self line:check(KDLevelOK, @"Signed in", nil)]]; [_body addArrangedSubview:[self buttons:@[KDButton(@"Start chatting", KDOrange(), ^{ [KDSetup.shared finish]; })]]]; }
    else if (s.stage == KDStageSignedOut) { [_body addArrangedSubview:[self label:@"Claude Code signs you in itself. It opens a page in your browser and may give you a code to paste into the terminal. Claude Deck never sees your password." color:KDDim() bold:NO]]; [_body addArrangedSubview:[self buttons:@[KDButton(s.signingIn ? @"Sign in again" : @"Sign in", KDOrange(), ^{ [KDSetup.shared signIn]; })]]]; }
    else [_body addArrangedSubview:[self label:@"Comes after step 2." color:KDDim() bold:NO]];
}
@end
