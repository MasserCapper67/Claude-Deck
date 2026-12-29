#import "KDTheme.h"
#import "KDLook.h"
CGFloat KDFontSize = 14;
UIColor *KDHex(uint32_t v) { return [UIColor colorWithRed:((v>>16)&255)/255.0 green:((v>>8)&255)/255.0 blue:(v&255)/255.0 alpha:1]; }
UIColor *KDBg(void) { return KDInkColor(KDInkBg); }
UIColor *KDPanel(void) { return KDInkColor(KDInkPanel); }
UIColor *KDText(void) { return KDInkColor(KDInkText); }
UIColor *KDDim(void) { return KDInkColor(KDInkDim); }
UIColor *KDOrange(void) { return KDInkColor(KDInkAccent); }
UIColor *KDGreen(void) { return KDHex(0x4EBA65); }
UIColor *KDRed(void) { return KDHex(0xFF6B80); }
UIColor *KDBlue(void) { return KDInkColor(KDInkLink); }
UIColor *KDYellow(void) { return KDHex(0xFFC107); }
UIColor *KDLine(void) { return KDInkColor(KDInkLine); }
UIColor *KDSel(void) { return KDInkColor(KDInkSel); }
UIFont *KDMono(CGFloat s, BOOL b) { return [UIFont monospacedSystemFontOfSize:s weight:b ? UIFontWeightBold : UIFontWeightRegular]; }
UIFont *KDBlockFont(CGFloat s) { return [UIFont fontWithName:@"Menlo-Regular" size:s] ?: KDMono(s, NO); }
NSAttributedString *KDStr(NSString *s, UIColor *c) { return [[NSAttributedString alloc] initWithString:s ?: @"" attributes:@{NSFontAttributeName: KDMono(KDFontSize, NO), NSForegroundColorAttributeName: c}]; }
NSAttributedString *KDStrB(NSString *s, UIColor *c) { return [[NSAttributedString alloc] initWithString:s ?: @"" attributes:@{NSFontAttributeName: KDMono(KDFontSize, YES), NSForegroundColorAttributeName: c}]; }
NSString *KDFirstProgram(NSArray<NSString *> *a) { for (NSString *p in a) if ([NSFileManager.defaultManager isExecutableFileAtPath:p]) return p; return a.firstObject; }
NSString *KDClaude(void) {
#ifdef KD_TEST
    if (getenv("KD_CLAUDE")) return @(getenv("KD_CLAUDE"));
#endif
    return KDFirstProgram(@[KD_HOME @"/claude-code-ios/bin/claude", @"/var/jb/usr/local/bin/claude", @"/var/jb/usr/bin/claude"]);   // the same order as PATH in KDProcess.m
}
NSString *KDShortPath(NSString *p) {
    static NSString *real; static dispatch_once_t once; dispatch_once(&once, ^{ char b[PATH_MAX]; if (realpath("/var/jb", b)) real = @(b); });
    if (real && ([p isEqual:real] || [p hasPrefix:[real stringByAppendingString:@"/"]])) p = [@"/var/jb" stringByAppendingString:[p substringFromIndex:real.length]];
    if ([p isEqualToString:KD_HOME]) return @"~";
    if ([p hasPrefix:KD_HOME @"/"]) return [@"~" stringByAppendingString:[p substringFromIndex:KD_HOME.length]];
    if ([p hasPrefix:@"/private/var/"]) return [p substringFromIndex:8];
    return p ?: @"";
}
NSString *KDBar(double f, int w) {
    f = MAX(0, MIN(1, f)); int n = (int)round(f * w);
    return [[@"" stringByPaddingToLength:n withString:@"█" startingAtIndex:0] stringByAppendingString:[@"" stringByPaddingToLength:w - n withString:@"░" startingAtIndex:0]];
}
NSString *KDDuration(double x) { long s = MAX(0, (long)x); return s < 60 ? [NSString stringWithFormat:@"%lds", s] : s < 3600 ? [NSString stringWithFormat:@"%ldm %lds", s / 60, s % 60] : [NSString stringWithFormat:@"%ldh %ldm %lds", s / 3600, s / 60 % 60, s % 60]; }
NSString *KDTokens(long long n) {
    if (n >= 1000000) return [NSString stringWithFormat:@"%.1fM", n / 1e6];
    if (n >= 1000) return [NSString stringWithFormat:@"%.1fk", n / 1e3];
    return [NSString stringWithFormat:@"%lld", n];
}
UIButton *KDButton(NSString *title, UIColor *color, void (^action)(void)) {
    UIButtonConfiguration *c = [UIButtonConfiguration plainButtonConfiguration];
    c.contentInsets = NSDirectionalEdgeInsetsMake(8, 11, 8, 11);
    c.titleLineBreakMode = NSLineBreakByTruncatingMiddle;
    c.titleTextAttributesTransformer = ^NSDictionary *(NSDictionary *d) {
        NSMutableDictionary *m = [d mutableCopy]; m[NSFontAttributeName] = KDMono(13, NO); return m; };
    c.title = title; c.baseForegroundColor = color;
    c.background.strokeColor = KDLine(); c.background.strokeWidth = 1; c.background.cornerRadius = 4; c.background.backgroundColor = KDPanel();
    return [UIButton buttonWithConfiguration:c primaryAction:action ? [UIAction actionWithHandler:^(UIAction *a) { action(); }] : nil];
}
void KDAlert(UIViewController *vc, NSString *t, NSString *m) {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:t message:m preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [vc presentViewController:a animated:YES completion:nil];
}
void KDConfirm(UIViewController *vc, NSString *t, NSString *m, NSString *ok, void (^yes)(void)) {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:t message:m preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:ok style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) { yes(); }]];
    [vc presentViewController:a animated:YES completion:nil];
}
void KDAsk(UIViewController *vc, NSString *t, NSString *m, NSString *initial, void (^done)(NSString *)) {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:t message:m preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f) { f.text = initial; f.font = KDMono(14, NO); f.autocapitalizationType = UITextAutocapitalizationTypeNone; }];
    __weak UIAlertController *w = a;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { done(w.textFields.firstObject.text ?: @""); }]];
    [vc presentViewController:a animated:YES completion:nil];
}
void KDAskName(UIViewController *vc, NSString *now, void (^suggest)(void), void (^done)(NSString *)) {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Rename chat" message:nil preferredStyle:UIAlertControllerStyleAlert]; __weak UIAlertController *w = a;
    [a addTextFieldWithConfigurationHandler:^(UITextField *f) { f.text = now; f.placeholder = @"Name"; f.font = KDMono(14, NO); f.clearButtonMode = UITextFieldViewModeWhileEditing; f.autocapitalizationType = UITextAutocapitalizationTypeSentences; f.returnKeyType = UIReturnKeyDone; }];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    if (suggest) [a addAction:[UIAlertAction actionWithTitle:@"Let Claude name it" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { suggest(); }]];
    UIAlertAction *ok = [UIAlertAction actionWithTitle:@"Rename" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { NSString *n = w.textFields.firstObject.text; if (n.length && ![n isEqual:now]) done(n); }]; [a addAction:ok]; a.preferredAction = ok;
    [vc presentViewController:a animated:YES completion:^{ [w.textFields.firstObject selectAll:nil]; }];
}
#ifdef KD_TEST
@interface KDFakeBoard : NSObject @property (copy) NSString *string; @end
@implementation KDFakeBoard @end
#endif
UIPasteboard *KDPasteboard(void) {
#ifdef KD_TEST
    static KDFakeBoard *b; if (!b) b = [KDFakeBoard new]; return (id)b;
#else
    return UIPasteboard.generalPasteboard;
#endif
}
void KDToast(UIView *v, NSString *t) {
    UILabel *l = [UILabel new]; l.text = [NSString stringWithFormat:@"  %@  ", t]; l.font = KDMono(13, NO); l.textColor = KDText(); l.backgroundColor = KDSel(); l.layer.borderColor = KDOrange().CGColor; l.layer.borderWidth = 1; l.layer.cornerRadius = 6; l.clipsToBounds = YES; l.userInteractionEnabled = NO; l.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview:l];
    [NSLayoutConstraint activateConstraints:@[[l.centerXAnchor constraintEqualToAnchor:v.centerXAnchor], [l.topAnchor constraintEqualToAnchor:v.safeAreaLayoutGuide.topAnchor constant:14], [l.heightAnchor constraintEqualToConstant:34], [l.widthAnchor constraintLessThanOrEqualToAnchor:v.widthAnchor constant:-24]]];
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, t); [UIView animateWithDuration:.3 delay:1.2 options:0 animations:^{ l.alpha = 0; } completion:^(BOOL f) { [l removeFromSuperview]; }];
}
void KDStyleTable(UITableView *t) {
    t.backgroundColor = KDBg(); t.separatorColor = KDLine(); t.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
}
