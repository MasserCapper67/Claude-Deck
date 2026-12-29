#import "KDPanels.h"
#import "KDTheme.h"
#import "KDLook.h"
#import "KDProcess.h"
#import "KDUpdate.h"
#import <WebKit/WebKit.h>
#import <sys/ioctl.h>
#import <sys/wait.h>
#import <signal.h>
@interface KDWeak : NSObject <WKScriptMessageHandler> @property (weak) id<WKScriptMessageHandler> t; @end
@implementation KDWeak - (void)userContentController:(WKUserContentController *)c didReceiveScriptMessage:(WKScriptMessage *)m { [_t userContentController:c didReceiveScriptMessage:m]; } @end
@interface KDTerminalVC () <WKScriptMessageHandler, WKNavigationDelegate> @end
@implementation KDTerminalVC { WKWebView *_web; int _fd; pid_t _pid; BOOL _ready, _ctrl; NSUInteger _gen; NSString *_command, *_cwd; int _cols, _rows; NSMutableData *_out; NSString *_insert; NSDate *_started; BOOL _flush; UIButton *_bCtrl; NSLayoutConstraint *_bottom; }
- (instancetype)init { if ((self = [super init])) { _fd = -1; _cols = 90; _rows = 30; _out = [NSMutableData data]; self.title = @"Terminal"; } return self; }
- (void)viewDidLoad {
    [super viewDidLoad]; self.view.backgroundColor = KDBg(); WKWebViewConfiguration *c = [WKWebViewConfiguration new]; KDWeak *h = [KDWeak new]; h.t = self; [c.userContentController addScriptMessageHandler:h name:@"pty"];
    _web = [[WKWebView alloc] initWithFrame:CGRectZero configuration:c]; _web.opaque = NO; _web.backgroundColor = KDBg(); _web.scrollView.scrollEnabled = NO; _web.navigationDelegate = self; __weak typeof(self) w = self;
    UIStackView *k = [UIStackView new]; k.spacing = 6; k.distribution = UIStackViewDistributionFill; NSArray *keys = @[@[@"esc", @"\x1b"], @[@"tab", @"\t"], @[@"⇧tab", @"\x1b[Z"], @[@"ctrl", @""], @[@"^C", @"\x03"], @[@"←", @"\x1b[D"], @[@"↓", @"\x1b[B"], @[@"↑", @"\x1b[A"], @[@"→", @"\x1b[C"], @[@"↵", @"\r"]];
    for (NSArray *x in keys) { UIButton *b = KDButton(x[0], KDText(), [x[1] length] ? ^{ [w send:x[1]]; } : ^{ typeof(self) s = w; if (s) [s ctrl:!s->_ctrl]; }); if (![x[1] length]) _bCtrl = b; [k addArrangedSubview:b]; }
    UIButton *pb = KDButton(@"paste", KDOrange(), ^{ [w pasteClip]; }); UIScrollView *ks = [UIScrollView new]; ks.showsHorizontalScrollIndicator = NO; k.translatesAutoresizingMaskIntoConstraints = NO; [ks addSubview:k];   // the keys scroll when there's no room; paste stays put
    for (UIView *b in [k.arrangedSubviews arrayByAddingObject:pb]) [b setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    for (UIView *v in @[_web, ks, pb]) { v.translatesAutoresizingMaskIntoConstraints = NO; [self.view addSubview:v]; } UILayoutGuide *g = self.view.safeAreaLayoutGuide; _bottom = [ks.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-6];
    [NSLayoutConstraint activateConstraints:@[[_web.topAnchor constraintEqualToAnchor:g.topAnchor constant:4], [_web.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:8], [_web.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-8], [_web.bottomAnchor constraintEqualToAnchor:ks.topAnchor constant:-6], [ks.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:8], [ks.trailingAnchor constraintEqualToAnchor:pb.leadingAnchor constant:-8], [pb.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-8], [pb.centerYAnchor constraintEqualToAnchor:ks.centerYAnchor],
        [k.leadingAnchor constraintEqualToAnchor:ks.contentLayoutGuide.leadingAnchor], [k.trailingAnchor constraintEqualToAnchor:ks.contentLayoutGuide.trailingAnchor], [k.topAnchor constraintEqualToAnchor:ks.contentLayoutGuide.topAnchor], [k.bottomAnchor constraintEqualToAnchor:ks.contentLayoutGuide.bottomAnchor], [ks.heightAnchor constraintEqualToAnchor:k.heightAnchor], _bottom]];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Restart" style:UIBarButtonItemStylePlain target:self action:@selector(restart)]; [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(dress) name:KDLookChanged object:nil]; [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(kb:) name:UIKeyboardWillChangeFrameNotification object:nil];
    NSURL *d = [[NSURL fileURLWithPath:KDUpdate.resources isDirectory:YES] URLByAppendingPathComponent:@"term"]; [_web loadFileURL:[d URLByAppendingPathComponent:@"term.html"] allowingReadAccessToURL:d];
}
- (void)dress {   // the page starts in Claude's colours
    KDLook *l = KDLook.current; self.view.backgroundColor = _web.backgroundColor = KDHex(l.bg); if (!_ready) return; NSString *(^h)(uint32_t) = ^(uint32_t c) { return [NSString stringWithFormat:@"#%06X", c]; };
    NSData *d = [NSJSONSerialization dataWithJSONObject:@{@"bg": h(l.bg), @"fg": h(l.ink), @"accent": h(l.accent), @"panel": h(l.panel), @"sel": h(l.sel), @"line": h(l.line), @"dim": h(l.dim), @"claude": @([l.key isEqual:@"claude"])} options:0 error:nil]; [_web evaluateJavaScript:[NSString stringWithFormat:@"dress(%@)", [[NSString alloc] initWithData:d encoding:4]] completionHandler:nil];
}
- (void)kb:(NSNotification *)n { CGRect f = [self.view convertRect:[n.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue] fromView:nil]; _bottom.constant = -6 - (f.size.height < 1 ? 0 : MAX(0, CGRectGetMaxY(self.view.bounds) - self.view.safeAreaInsets.bottom - f.origin.y)); [self.view layoutIfNeeded]; }
- (void)webView:(WKWebView *)w decidePolicyForNavigationAction:(WKNavigationAction *)a decisionHandler:(void (^)(WKNavigationActionPolicy))d { d(a.request.URL.isFileURL ? WKNavigationActionPolicyAllow : WKNavigationActionPolicyCancel); }
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)w { _ready = NO; [w reload]; }
- (void)pasteClip { NSString *t = KDPasteboard().string; if (t.length) [self js:@"paste" data:[t dataUsingEncoding:4]]; else KDToast(self.view, @"No text on the clipboard"); }
- (void)copySel { [_web evaluateJavaScript:@"copySel()" completionHandler:nil]; }
- (NSArray *)keyCommands { NSMutableArray *a = [NSMutableArray array]; for (NSArray *x in @[@[@"c", @"Copy", @"copySel"], @[@"v", @"Paste", @"pasteClip"]]) { UIKeyCommand *k = [UIKeyCommand commandWithTitle:x[1] image:nil action:NSSelectorFromString(x[2]) input:x[0] modifierFlags:UIKeyModifierCommand propertyList:nil]; k.wantsPriorityOverSystemBehavior = YES; [a addObject:k]; } return a; }
// Types a command at the prompt without running it.
- (void)insert:(NSString *)t cwd:(NSString *)cwd { _insert = t; if (!_ready) { _cwd = _cwd ?: cwd; (void)self.view; return; } if (_fd < 0) { _cwd = cwd ?: _cwd; [self restart]; } else [self flushInsert]; }
- (void)flushInsert {
    if (!_insert.length || _fd < 0) return; int ms = -_started.timeIntervalSinceNow < 8 ? 8000 : 1200;   // a new shell needs a moment to show its prompt
    [_web evaluateJavaScript:[NSString stringWithFormat:@"insert('%@',%d)", [[_insert dataUsingEncoding:4] base64EncodedStringWithOptions:0], ms] completionHandler:nil];
}
- (void)ctrl:(BOOL)on { _ctrl = on; UIButtonConfiguration *c = _bCtrl.configuration; c.baseForegroundColor = on ? KDOrange() : KDText(); _bCtrl.configuration = c; }
- (void)js:(NSString *)f data:(NSData *)d { [_web evaluateJavaScript:[NSString stringWithFormat:@"%@('%@')", f, [d base64EncodedStringWithOptions:0]] completionHandler:nil]; }
- (void)send:(NSString *)s {
    if (_ctrl && s.length == 1) { unichar c = [s.uppercaseString characterAtIndex:0]; if (c >= '@' && c <= '_') s = [NSString stringWithFormat:@"%C", (unichar)(c & 31)]; [self ctrl:NO]; }
    if (_fd < 0) { if ([s isEqual:@"\r"]) [self restart]; return; } NSData *d = [s dataUsingEncoding:4]; int fd = _fd; const char *p = d.bytes; size_t l = d.length; int tries = 0; while (l && tries < 200) { ssize_t n = write(fd, p, l); if (n < 0) { if (errno == EAGAIN || errno == EINTR) { usleep(2000); tries++; continue; } break; } p += n; l -= n; }
}
- (void)userContentController:(WKUserContentController *)c didReceiveScriptMessage:(WKScriptMessage *)m {
    NSDictionary *b = m.body; if (![b isKindOfClass:NSDictionary.class]) return; if (b[@"d"]) { [self send:b[@"d"]]; return; }
    if ([b[@"copy"] isKindOfClass:NSString.class]) { KDPasteboard().string = b[@"copy"]; KDToast(self.view, @"Copied"); return; } if (b[@"paste"]) { [self pasteClip]; return; } if (b[@"tick"]) { [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred]; return; }
    if (b[@"busy"]) { KDPasteboard().string = _insert; _insert = nil; KDAlert(self, @"The terminal is busy", @"A program is running in it. The command is on the clipboard: tap paste when the prompt is back."); return; }
    if (b[@"cols"]) { _cols = MAX(20, [b[@"cols"] intValue]); _rows = MAX(5, [b[@"rows"] intValue]); struct winsize z = {.ws_row = _rows, .ws_col = _cols}; if (_fd >= 0) ioctl(_fd, TIOCSWINSZ, &z); if (!_ready) { _ready = YES; [self dress]; if (_fd < 0) [self launch]; } }
}
- (void)run:(NSString *)cmd cwd:(NSString *)cwd { _command = cmd; _cwd = cwd ?: KD_HOME; if (_ready) [self restart]; else (void)self.view; }
- (BOOL)working { if (_fd < 0 || _pid <= 0) return NO; pid_t g = tcgetpgrp(_fd); return g > 0 && g != _pid; }   // something else than the shell itself has the terminal
- (void)shutdown { _gen++; if (_pid > 0) { kill(-_pid, SIGHUP); _pid = 0; } if (_fd >= 0) _fd = -1; }
- (void)restart { [self shutdown]; [_web evaluateJavaScript:@"term.reset()" completionHandler:nil]; [self launch]; }
- (void)launch {
    // the login shell stays open after the command, so output remains visible
    NSString *z = @"/var/jb/usr/bin/zsh"; NSArray *a = _command.length ? @[z, @"-ic", [NSString stringWithFormat:@"%@; exec %@ -il", _command, z]] : @[z, @"-il"]; _command = nil; int m = -1; pid_t p = KDSpawnPty(a, _cwd ?: KD_HOME, _cols, _rows, &m);
    if (p < 0) { [self js:@"put" data:[[NSString stringWithFormat:@"Could not start a shell: %s\r\n", strerror(-p)] dataUsingEncoding:4]]; return; }
    _fd = m; _pid = p; _started = NSDate.date; [self flushInsert]; NSUInteger gen = ++_gen; __weak typeof(self) w = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ char b[16384]; ssize_t n; while ((n = read(m, b, sizeof b)) > 0 || (n < 0 && errno == EINTR)) if (n > 0) { NSData *d = [NSData dataWithBytes:b length:n]; dispatch_sync(dispatch_get_main_queue(), ^{ [w output:d gen:gen]; }); }
        int st; while (waitpid(p, &st, 0) < 0 && errno == EINTR) {} dispatch_async(dispatch_get_main_queue(), ^{ typeof(self) s = w; if (s && s->_gen == gen) { s->_fd = -1; s->_pid = 0; [s js:@"put" data:[@"\r\n[Process ended. Press ↵ to start a new shell]\r\n" dataUsingEncoding:4]]; } close(m); }); });
}
- (void)output:(NSData *)d gen:(NSUInteger)g { if (g != _gen) return; [_out appendData:d]; if (_flush) return; _flush = YES; __weak typeof(self) w = self; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 12 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ typeof(self) s = w; if (!s) return; s->_flush = NO; [s js:@"put" data:s->_out]; s->_out.length = 0; }); }
- (void)viewDidAppear:(BOOL)a { [super viewDidAppear:a]; [_web evaluateJavaScript:@"fit()" completionHandler:nil]; }
@end
