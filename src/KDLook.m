#import "KDLook.h"
#import "KDTheme.h"
#import <objc/runtime.h>
#import <QuartzCore/QuartzCore.h>
NSNotificationName const KDLookChanged = @"KDLookChanged";
@implementation KDLook { @public uint32_t _ink[KDInkCount]; NSArray<UIColor *> *_plain, *_live, *_live2; double _own; }   // _own: 1 for Claude, in between during a change
// Looks are made once and never freed: text is also rendered on other threads while the look changes.
static NSMutableDictionary<NSString *, KDLook *> *made; static __unsafe_unretained KDLook *volatile now, *volatile shown;   // now: what the app wears; shown: what is drawn, on its way there during a change
static uint32_t rgb(CGFloat h, CGFloat s, CGFloat b) { CGFloat r, g, l, a; [[UIColor colorWithHue:h saturation:s brightness:b alpha:1] getRed:&r green:&g blue:&l alpha:&a]; return (uint32_t)lround(r * 255) << 16 | (uint32_t)lround(g * 255) << 8 | (uint32_t)lround(l * 255); }
static uint32_t mix(uint32_t a, uint32_t b, double t) { uint32_t o = 0; for (int s = 0; s < 24; s += 8) { double x = (a >> s) & 255, y = (b >> s) & 255; o |= (uint32_t)lround(x + (y - x) * t) << s; } return o; }
static double light(uint32_t c) { double o = 0, k[3] = {.0722, .7152, .2126}; for (int i = 0; i < 3; i++) { double x = ((c >> (8 * i)) & 255) / 255.; o += k[i] * (x <= .03928 ? x / 12.92 : pow((x + .055) / 1.055, 2.4)); } return o; }
static double contrast(uint32_t a, uint32_t b) { double x = light(a) + .05, y = light(b) + .05; return x > y ? x / y : y / x; }
static char inkKey;
- (void)finish {
    // Two sets of objects for the same colours, one for during a change: views skip an update when the object is the one they have.
    NSMutableArray *p = [NSMutableArray array], *l = [NSMutableArray array], *l2 = [NSMutableArray array]; for (int i = 0; i < KDInkCount; i++) { [p addObject:KDHex(_ink[i])]; for (NSMutableArray *a in @[l, l2]) [a addObject:[UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *t) { return shown->_plain[i]; }]]; for (NSArray *a in @[p, l, l2]) objc_setAssociatedObject(a.lastObject, &inkKey, @(i), OBJC_ASSOCIATION_RETAIN); } _plain = p; _live = l; _live2 = l2;
}
+ (KDLook *)make:(NSString *)key mascot:(NSString *)m skin:(uint32_t)skin link:(uint32_t)link {
    KDLook *k = [KDLook new]; k->_key = key; k->_mascot = m; k->_skin = skin; CGFloat h, s, b, a; [KDHex(skin) getHue:&h saturation:&s brightness:&b alpha:&a]; CGFloat q = MIN(1, s / .55);   // pale colours get a pale background
    uint32_t v[KDInkCount] = {[KDInkBg] = rgb(h, .59 * q, .125), [KDInkPanel] = rgb(h, .54 * q, .18), [KDInkText] = rgb(h, .07 * q, .976), [KDInkDim] = rgb(h, .24 * q, .68), [KDInkLink] = link, [KDInkLine] = rgb(h, .49 * q, .353), [KDInkSel] = rgb(h, .55 * q, .25)};
    for (double d = .245; d > .19 && (contrast(0xFF6B80, v[KDInkSel]) < 4.6 || contrast(0x4EBA65, v[KDInkSel]) < 4.6); d -= .005) v[KDInkSel] = rgb(h, .55 * q, d);   // red and green keep their meaning, so the background gives way
    for (int i = 0; i < 20 && contrast(v[KDInkDim], v[KDInkSel]) < 4.6; i++) v[KDInkDim] = mix(v[KDInkDim], 0xFFFFFF, .04);
    uint32_t c = skin; for (int i = 0; i < 20 && contrast(c, v[KDInkSel]) < 4.6; i++) c = mix(c, 0xFFFFFF, .08); v[KDInkAccent] = c; v[KDInkTrack] = mix(v[KDInkBg], link, .3); memcpy(k->_ink, v, sizeof v); return k;
}
+ (KDLook *)keep:(NSString *)key by:(KDLook *(^)(void))b { @synchronized (KDLook.class) { if (!made) made = [NSMutableDictionary dictionary]; KDLook *k = made[key]; if (!k) { k = b(); [k finish]; made[key] = k; } return k; } }
+ (KDLook *)claude { return [self keep:@"claude" by:^{ KDLook *k = [KDLook new]; k->_key = @"claude"; k->_own = 1; k->_mascot = @"clawd"; k->_skin = 0xD77757; uint32_t v[KDInkCount] = {[KDInkBg] = 0x141413, [KDInkPanel] = 0x1F1E1C, [KDInkText] = 0xF0EEE6, [KDInkDim] = 0x918F87, [KDInkAccent] = 0xD97757, [KDInkLink] = 0xB1B9F9, [KDInkLine] = 0x45433E, [KDInkSel] = 0x2A2926, [KDInkTrack] = 0x505370}; memcpy(k->_ink, v, sizeof v); return k; }]; }
+ (KDLook *)named:(NSString *)n {
    if ([n isEqual:@"claude"]) return self.claude; NSDictionary *t = @{@"deepseek": @[@"whale", @0x4D6BFE, @0x8FD3FF], @"qwen": @[@"capybara", @0x8B6CF6, @0x9CCBFF], @"glm": @[@"owl", @0x2BB5A0, @0xA9D4FF], @"kimi": @[@"moon", @0xE6C35C, @0xB9C2FF], @"openrouter": @[@"octopus", @0xD65DB1, @0xC4B8FF]}; NSArray *x = t[n ?: @""]; if (!x) { n = @"other"; x = @[@"robot", @0x8FA3B8, @0xA5CDF5]; }
    return [self keep:n by:^{ return [self make:n mascot:x[0] skin:[x[1] unsignedIntValue] link:[x[2] unsignedIntValue]]; }];
}
+ (NSArray *)swatches { return @[@"8FA3B8", @"3BA7E0", @"4D6BFE", @"8B6CF6", @"D65DB1", @"E0655C", @"E6C35C", @"7DB860", @"2BB5A0"]; }
- (KDLook *)withColor:(NSString *)hex {
    hex = [hex isKindOfClass:NSString.class] ? hex.uppercaseString : nil; if (!hex || ![hex rangeOfString:@"^[0-9A-F]{6}$" options:NSRegularExpressionSearch].length || [_key isEqual:@"claude"]) return self; uint32_t c = (uint32_t)strtoul(hex.UTF8String, NULL, 16); if (c == _skin) return self; NSString *k = [NSString stringWithFormat:@"%@ %@", _mascot, hex], *m = _mascot;
    return [KDLook keep:k by:^{ return [KDLook make:k mascot:m skin:c link:mix(c, 0xE6F2FF, .65)]; }];
}
- (uint32_t)accent { return _ink[KDInkAccent]; } - (uint32_t)link { return _ink[KDInkLink]; } - (uint32_t)bg { return _ink[KDInkBg]; } - (uint32_t)panel { return _ink[KDInkPanel]; } - (uint32_t)line { return _ink[KDInkLine]; } - (uint32_t)sel { return _ink[KDInkSel]; } - (uint32_t)ink { return _ink[KDInkText]; } - (uint32_t)dim { return _ink[KDInkDim]; } - (uint32_t)track { return _ink[KDInkTrack]; }
+ (KDLook *)current { if (!now) { KDLook *c = self.claude; shown = c; now = c; } return now; }
/// Until it is painted, everything is still drawn in the old colours, also what is new on screen.
+ (BOOL)wear:(KDLook *)l { if (!l || l == self.current) return NO; [self settle]; now = l; [NSNotificationCenter.defaultCenter postNotificationName:KDLookChanged object:nil]; return YES; }
UIColor *KDInkColor(KDInk i) { KDLook *k = KDLook.current; return shown == k ? k->_live[i] : k->_live2[i]; }
UIColor *KDClaudeOr(uint32_t c) { return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *t) { KDLook *k = shown; return KDHex(mix(k->_ink[KDInkAccent], c, k->_own)); }]; }
#pragma mark On screen
static char borderKey;
void KDBorder(UIView *v, UIColor *c) { objc_setAssociatedObject(v, &borderKey, c, OBJC_ASSOCIATION_RETAIN_NONATOMIC); v.layer.borderColor = c.CGColor; }
void KDBorders(UIView *v) { UIColor *c = objc_getAssociatedObject(v, &borderKey); if (c) v.layer.borderColor = c.CGColor; for (UIView *x in v.subviews) KDBorders(x); }
/// The same colour of the look that is shown, as another object. Buttons don't reliably look again by themselves.
static UIColor *ink(KDInk i) { return shown == now ? now->_live[i] : shown->_plain[i]; }
static UIColor *renew(UIColor *c) { NSNumber *i = c ? objc_getAssociatedObject(c, &inkKey) : nil; return i ? ink(i.intValue) : c; }
/// A view hands out a plain copy of its background, so the colour it got during a change is remembered next to it.
static void ground(UIView *v) {
    static char oursKey; UIColor *b = v.backgroundColor, *ours = objc_getAssociatedObject(v, &oursKey); if (!b && !ours) return; if (b && ours && !objc_getAssociatedObject(b, &inkKey) && CGColorEqualToColor(b.CGColor, ours.CGColor)) b = ours;
    UIColor *n = renew(b); if (n != b) v.backgroundColor = n; BOOL moving = shown != now && n != nil && objc_getAssociatedObject(n, &inkKey) != nil; if (moving || ours) objc_setAssociatedObject(v, &oursKey, moving ? n : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static void again(UIView *v) {
    static Class web; if (!web) web = NSClassFromString(@"WKWebView"); if (shown != now && v.hidden) return;   // the last step does everything
    ground(v); if ([v isKindOfClass:UITableView.class]) { UITableView *t = (id)v; t.separatorColor = renew(t.separatorColor); } if (web && [v isKindOfClass:web]) return;
    if ([v isKindOfClass:UINavigationBar.class] || [v isKindOfClass:UITextView.class] || [v isKindOfClass:UITextField.class]) v.tintColor = ink(KDInkAccent);
    if ([v isKindOfClass:UIButton.class] && ((UIButton *)v).configuration) { UIButton *u = (id)v; UIButtonConfiguration *c = u.configuration; c.baseForegroundColor = renew(c.baseForegroundColor); c.background.strokeColor = renew(c.background.strokeColor); c.background.backgroundColor = renew(c.background.backgroundColor); u.configuration = c; }
    [v setNeedsDisplay]; for (UIView *x in v.subviews) again(x);
}
static void paint(UIWindow *w) { w.tintColor = ink(KDInkAccent); KDBorders(w); again(w); }
+ (void)repaint:(UIWindow *)w {
    if (!w) return; if (shown != now) [self settle]; UIUserInterfaceStyle s = w.overrideUserInterfaceStyle; w.overrideUserInterfaceStyle = UIUserInterfaceStyleLight; w.overrideUserInterfaceStyle = s;   // makes every view ask for its colours again; nothing is shown in between
    paint(w);
}
#pragma mark Change
// Only colours move, step by step; what is on screen is already the new content.
static NSTimer *ticker; static CFTimeInterval began; static NSArray<KDLook *> *steps; static NSHashTable<UIWindow *> *windows;
#define STEPS 16
#define SECONDS .5
+ (BOOL)changing { return shown != now; }
+ (void)change:(NSArray<UIWindow *> *)w {
    KDLook *a = shown, *b = self.current; if (!w.count || a == b) { [self settle]; for (UIWindow *x in w) [self repaint:x]; return; }
    NSMutableArray *s = [NSMutableArray array]; for (int i = 0; i < STEPS; i++) { double t = (double)i / STEPS, p = t * t * (3 - 2 * t); [s addObject:[self keep:[NSString stringWithFormat:@"%@>%@ %d", a->_key, b->_key, i] by:^{ KDLook *k = [KDLook new]; k->_key = @"between"; k->_mascot = b->_mascot; k->_skin = b->_skin; k->_own = a->_own + (b->_own - a->_own) * p; for (int j = 0; j < KDInkCount; j++) k->_ink[j] = mix(a->_ink[j], b->_ink[j], p); return k; }]]; }
    steps = s; windows = [NSHashTable weakObjectsHashTable]; for (UIWindow *x in w) [windows addObject:x]; [self show:0]; [ticker invalidate]; began = CACurrentMediaTime(); ticker = [NSTimer timerWithTimeInterval:1 / 40. repeats:YES block:^(NSTimer *t) { NSInteger n = (CACurrentMediaTime() - began) / SECONDS * STEPS; if (n >= STEPS) [KDLook settle]; else if (steps[n] != shown) [KDLook show:n]; }]; [NSRunLoop.mainRunLoop addTimer:ticker forMode:NSRunLoopCommonModes];
}
+ (void)show:(NSInteger)i { shown = steps[i]; for (UIWindow *x in windows) paint(x); }
/// Goes to the end at once.
+ (void)settle { [ticker invalidate]; ticker = nil; if (shown == self.current) return; NSArray *w = windows.allObjects; windows = nil; steps = nil; shown = now; for (UIWindow *x in w) [self repaint:x]; }
@end
