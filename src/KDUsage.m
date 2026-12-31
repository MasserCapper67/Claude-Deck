#import "KDUsage.h"
#import "KDModels.h"
#import "KDCredit.h"
#import "KDTheme.h"
#import "KDLook.h"
#import "KDRoot.h"
#import "KDChatVC.h"
// Colours, wording and layout were recorded from the real screens (2.1.358): see tests/record.
#define GREY KDHex(0xA8A8A8)
#define FILL KDBlue()
#define TRACK KDInkColor(KDInkTrack)
#define DICT(x) ([(x) isKindOfClass:NSDictionary.class] ? (NSDictionary *)(x) : nil)
#define ARR(x) ([(x) isKindOfClass:NSArray.class] ? (NSArray *)(x) : nil)
#define NUM(x) ([(x) isKindOfClass:NSNumber.class] ? (NSNumber *)(x) : nil)
#define STRING(x) ([(x) isKindOfClass:NSString.class] ? (NSString *)(x) : nil)

@implementation KDStats
+ (KDStats *)load:(NSString *)dir {
    NSMutableDictionary<NSString *, NSDictionary *> *seen = [NSMutableDictionary dictionary]; NSFileManager *fm = NSFileManager.defaultManager;
    NSISO8601DateFormatter *iso = [NSISO8601DateFormatter new]; iso.formatOptions |= NSISO8601DateFormatWithFractionalSeconds; NSDateFormatter *df = [NSDateFormatter new]; df.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]; df.dateFormat = @"yyyy-MM-dd";
    NSData *need = [@"\"usage\"" dataUsingEncoding:4], *kind = [@"\"assistant\"" dataUsingEncoding:4];
    for (NSString *p in [fm enumeratorAtPath:dir]) {
        if (![p.pathExtension isEqual:@"jsonl"]) continue; NSData *d = [NSData dataWithContentsOfFile:[dir stringByAppendingPathComponent:p] options:NSDataReadingMappedAlways error:nil]; const char *b = d.bytes; NSUInteger at = 0, len = d.length;
        while (at < len) @autoreleasepool {
            const char *nl = memchr(b + at, '\n', len - at); NSUInteger end = nl ? (NSUInteger)(nl - b) : len; NSData *line = [NSData dataWithBytesNoCopy:(void *)(b + at) length:end - at freeWhenDone:NO]; at = end + 1; NSRange all = NSMakeRange(0, line.length);
            if ([line rangeOfData:kind options:0 range:all].location == NSNotFound || [line rangeOfData:need options:0 range:all].location == NSNotFound) continue;
            NSDictionary *o = DICT([NSJSONSerialization JSONObjectWithData:line options:0 error:nil]), *m = DICT(o[@"message"]), *u = DICT(m[@"usage"]); NSString *model = STRING(m[@"model"]), *mid = STRING(m[@"id"]), *ts = STRING(o[@"timestamp"]);
            if (![o[@"type"] isEqual:@"assistant"] || !u || !mid || !ts || !model || [model isEqual:@"<synthetic>"]) continue; NSNumber *out = NUM(u[@"output_tokens"]) ?: @0; if (seen[mid] && [seen[mid][@"out"] longLongValue] >= out.longLongValue) continue;
            NSDate *t = [iso dateFromString:ts]; if (!t) continue;
            seen[mid] = @{@"day": [df stringFromDate:t], @"model": [model copy], @"session": STRING(o[@"sessionId"]) ?: p, @"in": NUM(u[@"input_tokens"]) ?: @0, @"out": out, @"read": NUM(u[@"cache_read_input_tokens"]) ?: @0, @"write": NUM(u[@"cache_creation_input_tokens"]) ?: @0};
        }
    }
    KDStats *s = [KDStats new]; s.rows = seen.allValues; NSMutableDictionary *days = [NSMutableDictionary dictionary]; for (NSDictionary *r in s.rows) days[r[@"day"]] = @([days[r[@"day"]] longLongValue] + [r[@"in"] longLongValue] + [r[@"out"] longLongValue] + [r[@"read"] longLongValue] + [r[@"write"] longLongValue]); s.days = days; return s;
}
@end

@interface KDDraw : UIView @property (copy) void (^paint)(CGSize s); @property CGFloat height; @end
@implementation KDDraw
- (instancetype)initWithHeight:(CGFloat)h label:(NSString *)l paint:(void (^)(CGSize))p { if ((self = [super initWithFrame:CGRectZero])) { _height = h; _paint = p; self.backgroundColor = UIColor.clearColor; self.contentMode = UIViewContentModeRedraw; self.isAccessibilityElement = l != nil; self.accessibilityLabel = l; } return self; }
- (CGSize)intrinsicContentSize { return CGSizeMake(UIViewNoIntrinsicMetric, _height); }
- (void)drawRect:(CGRect)r { _paint(self.bounds.size); }
@end
@interface KDMeter : KDDraw @property double value, now, shown; @property UIColor *color; @end   // the two-tone bar; `now` is how much of the time has passed
@implementation KDMeter { NSTimer *_t; }
- (void)drawRect:(CGRect)r {
    CGSize s = self.bounds.size; [TRACK setFill]; UIRectFill(CGRectMake(0, 0, s.width, s.height)); [_color setFill]; UIRectFill(CGRectMake(0, 0, s.width * MAX(0, MIN(1, _shown)), s.height));
    if (_now >= 0) { [UIColor.whiteColor setFill]; CGFloat x = MIN(s.width - 3, MAX(0, s.width * _now - 1.5)); UIRectFill(CGRectMake(x, 0, 3, s.height)); }
}
- (void)didMoveToWindow { [super didMoveToWindow]; [_t invalidate]; _t = nil; if (!self.window || _shown == _value) return; if (UIAccessibilityIsReduceMotionEnabled()) { _shown = _value; [self setNeedsDisplay]; return; }
    __weak typeof(self) w = self; __block int n = 0; _t = [NSTimer timerWithTimeInterval:1 / 30. repeats:YES block:^(NSTimer *t) { typeof(self) q = w; if (!q || ++n >= 15) { q.shown = q.value; [t invalidate]; } else q.shown = q.value * (1 - pow(1 - n / 15., 3)); [q setNeedsDisplay]; }]; [NSRunLoop.mainRunLoop addTimer:_t forMode:NSRunLoopCommonModes]; }
@end

static NSString *modelName(NSString *m) {   // claude-opus-5-6 -> Opus 5.6
    NSMutableArray *p = [[m componentsSeparatedByString:@"-"] mutableCopy]; if (p.count < 3 || ![p[0] isEqual:@"claude"]) return m; [p removeObjectAtIndex:0]; NSString *n = [p[0] capitalizedString]; [p removeObjectAtIndex:0];
    NSMutableArray *v = [NSMutableArray array]; for (NSString *x in p) if (x.length < 3 && x.intValue) [v addObject:x]; return v.count ? [NSString stringWithFormat:@"%@ %@", n, [v componentsJoinedByString:@"."]] : n;
}
static NSString *duration(double s) { long t = (long)s; return t >= 3600 ? [NSString stringWithFormat:@"%ldh %ldm", t / 3600, t % 3600 / 60] : t >= 60 ? [NSString stringWithFormat:@"%ldm %lds", t / 60, t % 60] : [NSString stringWithFormat:@"%lds", t]; }
static NSDateFormatter *english(NSString *format) { NSDateFormatter *f = [NSDateFormatter new]; f.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]; f.dateFormat = format; return f; }

@implementation KDUsageVC { UIScrollView *_scroll; UIStackView *_tabs, *_body; NSString *_usageError, *_ctxError; NSArray<KDCredit *> *_credit; NSString *_creditError; BOOL _week, _busy; NSInteger _range; CGFloat _width; NSDate *_at; NSTimer *_poll; BOOL _grow; }
- (void)viewDidLoad {
    [super viewDidLoad]; self.title = @"Usage"; self.view.backgroundColor = KDBg(); _scroll = [UIScrollView new]; _scroll.alwaysBounceVertical = YES; _tabs = [UIStackView new]; _tabs.spacing = 8; _body = [UIStackView new]; _body.axis = UILayoutConstraintAxisVertical; _body.spacing = 6;
    UIView *rule = [UIView new]; rule.backgroundColor = KDLine(); for (UIView *v in @[_scroll, _tabs, rule]) { v.translatesAutoresizingMaskIntoConstraints = NO; [self.view addSubview:v]; } _body.translatesAutoresizingMaskIntoConstraints = NO; [_scroll addSubview:_body]; UILayoutGuide *g = self.view.safeAreaLayoutGuide, *c = _scroll.contentLayoutGuide;
    NSLayoutConstraint *full = [_body.widthAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.widthAnchor constant:-36]; full.priority = 900;
    [NSLayoutConstraint activateConstraints:@[[_tabs.topAnchor constraintEqualToAnchor:g.topAnchor constant:12], [_tabs.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:18], [rule.topAnchor constraintEqualToAnchor:_tabs.bottomAnchor constant:12], [rule.leadingAnchor constraintEqualToAnchor:g.leadingAnchor], [rule.trailingAnchor constraintEqualToAnchor:g.trailingAnchor], [rule.heightAnchor constraintEqualToConstant:1],
        [_scroll.topAnchor constraintEqualToAnchor:rule.bottomAnchor], [_scroll.leadingAnchor constraintEqualToAnchor:g.leadingAnchor], [_scroll.trailingAnchor constraintEqualToAnchor:g.trailingAnchor], [_scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_body.topAnchor constraintEqualToAnchor:c.topAnchor constant:16], [_body.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:18], [_body.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-18], [_body.bottomAnchor constraintEqualToAnchor:c.bottomAnchor constant:-40], full, [_body.widthAnchor constraintLessThanOrEqualToConstant:860]]];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(load)]; [self redraw];
}
- (void)viewWillAppear:(BOOL)a { [super viewWillAppear:a]; _grow = YES; [self redraw]; [self load]; __weak typeof(self) w = self; [_poll invalidate]; _poll = [NSTimer scheduledTimerWithTimeInterval:60 repeats:YES block:^(NSTimer *t) { [w load]; }]; }
- (void)viewDidDisappear:(BOOL)a { [super viewDidDisappear:a]; [_poll invalidate]; _poll = nil; }
- (void)dealloc { [_poll invalidate]; }
- (void)viewDidLayoutSubviews { [super viewDidLayoutSubviews]; CGFloat w = _scroll.bounds.size.width; if ((w < 620) != (_width < 620)) { _width = w; [self redraw]; } _width = w; }
- (void)setPage:(NSInteger)p { _page = p; _grow = YES; if (self.isViewLoaded) { [self redraw]; [_scroll setContentOffset:CGPointZero animated:NO]; if (p == 2 && !_stats) [self loadStats]; } }
- (void)load {
    KDChatVC *c = KDRoot.shared.chat; [c ensureStarted]; __weak typeof(self) w = self;
    [c.session control:@{@"subtype": @"get_usage"} done:^(NSDictionary *r, NSString *e) { typeof(self) s = w; if (!s) return; s->_usageError = e; if (r) { s.usage = r; s->_at = NSDate.date; } if (s.page == 0) [s redraw]; }];
    [c.session control:@{@"subtype": @"get_context_usage"} done:^(NSDictionary *r, NSString *e) { typeof(self) s = w; if (!s) return; s->_ctxError = e; if (r) s.context = r; if (s.page == 1) [s redraw]; }];
    if (_page == 2) [self loadStats];
    KDProvider *p = KDCredit.provider; if (!p) { _credit = nil; _creditError = nil; return; }
    [KDCredit load:p done:^(NSArray *a, NSString *e) { typeof(self) s = w; if (!s) return; s->_creditError = e; if (a) s->_credit = a; if (s.page == 0) [s redraw]; }];
}
- (void)credits {
    KDProvider *p = KDCredit.provider; if (!p) return; __weak typeof(self) w = self; NSString *name = p.name; if (_body.arrangedSubviews.count) [self gap:20]; [self text:KDStrB([name stringByAppendingString:@" credits"], KDText())];
    if (!_credit) { [self text:KDStr(_creditError ? [@"Couldn't load the balance: " stringByAppendingString:_creditError] : @"✻ Asking for the balance…", _creditError ? KDRed() : GREY)]; return; }
    for (KDCredit *c in _credit) {
        double q = c.percent; NSString *l = [NSString stringWithFormat:q > 0 && q < 1 ? @"<1%% left" : @"%.0f%% left", q]; [self bar:q now:-1 color:!c.enough || q <= 10 ? KDRed() : q <= 25 ? KDYellow() : FILL label:[NSString stringWithFormat:@"%@ credits, %@", name, l] trail:l];
        [self text:[self s:@[[c money:c.left], !c.enough ? KDRed() : KDText(), [NSString stringWithFormat:@" left of %@%@", [c money:c.full], c.granted > 0 ? [NSString stringWithFormat:@" · %@ of it is a gift", [c money:c.granted]] : @""], GREY]]];
        if (!c.enough) [self text:KDStr([NSString stringWithFormat:@"This isn't enough for requests. Chats with %@ stop until you top up.", name], KDRed())];
        [self text:KDStr(c.chosen ? @"You set the 100% mark. It moves by itself when you top up." : [NSString stringWithFormat:@"100%% is the balance on %@, the highest since the last top-up that this app saw.", [english(@"MMM d") stringFromDate:c.since]], KDDim())];
        UIStackView *b = [[UIStackView alloc] initWithArrangedSubviews:@[KDButton(@"Top up", KDGreen(), ^{ [UIApplication.sharedApplication openURL:[NSURL URLWithString:KDTopUp] options:@{} completionHandler:nil]; }), KDButton(@"Set 100%", KDText(), ^{ [w mark:c]; }), [UIView new]]]; b.spacing = 8; [self gap:10]; [_body addArrangedSubview:b];
    }
    if (_creditError) [self text:KDStr([@"Couldn't refresh the balance: " stringByAppendingString:_creditError], KDYellow())];
}
- (void)mark:(KDCredit *)c {
    __weak typeof(self) w = self; KDAsk(self, @"What is 100%?", [NSString stringWithFormat:@"Usually what you paid in last. %@ is left now.", [c money:c.left]], [NSString stringWithFormat:@"%.2f", c.full], ^(NSString *t) {
        typeof(self) s = w; NSString *n = [[t stringByReplacingOccurrencesOfString:@"," withString:@"."] stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"0123456789."].invertedSet]; if (!s || !n.length) return;
        if ([c setFull:n.doubleValue]) [s redraw]; else KDAlert(s, @"That can't be 100%", [NSString stringWithFormat:@"It has to be at least what is left now, %@.", [c money:c.left]]); });
}
- (void)loadStats { if (_busy) return; _busy = YES; __weak typeof(self) w = self; dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ KDStats *x = [KDStats load:KD_HOME @"/.claude/projects"]; dispatch_async(dispatch_get_main_queue(), ^{ typeof(self) s = w; if (!s) return; s->_busy = NO; s.stats = x; if (s.page == 2) [s redraw]; }); }); }
#pragma mark Pieces
- (UILabel *)text:(NSAttributedString *)t { UILabel *l = [UILabel new]; l.numberOfLines = 0; l.attributedText = t; [_body addArrangedSubview:l]; return l; }
- (NSMutableAttributedString *)s:(NSArray *)parts { NSMutableAttributedString *o = [NSMutableAttributedString new]; for (NSUInteger i = 0; i + 1 < parts.count; i += 2) [o appendAttributedString:KDStr(parts[i], parts[i + 1])]; return o; }
- (void)gap:(CGFloat)h { UIView *l = _body.arrangedSubviews.lastObject; if (l) [_body setCustomSpacing:h afterView:l]; }
- (void)head:(NSString *)t { [self gap:26]; [self text:KDStrB(t, KDText())]; }
- (UIButton *)pill:(NSString *)t on:(BOOL)on do:(void (^)(void))d { UIButton *b = KDButton(t, on ? UIColor.blackColor : KDText(), d); UIButtonConfiguration *c = b.configuration; c.background.backgroundColor = on ? FILL : UIColor.clearColor; c.background.strokeWidth = 0; c.background.cornerRadius = 0; b.configuration = c; if (on) b.accessibilityTraits |= UIAccessibilityTraitSelected; return b; }
- (void)pills:(NSArray<NSString *> *)n on:(NSInteger)on pick:(void (^)(NSInteger))d { UIStackView *s = [UIStackView new]; s.spacing = 6; for (NSUInteger i = 0; i < n.count; i++) [s addArrangedSubview:[self pill:n[i] on:(NSInteger)i == on do:^{ d(i); }]]; [s addArrangedSubview:[UIView new]]; [_body addArrangedSubview:s]; }
- (UIColor *)heat:(double)pct { NSDictionary *m = DICT(DICT(_usage[@"rate_limits"])[@"meter"]); double wn = NUM(m[@"warning"]) ? [m[@"warning"] doubleValue] : 75, cr = NUM(m[@"critical"]) ? [m[@"critical"] doubleValue] : 90; return pct >= cr ? KDRed() : pct >= wn ? KDYellow() : FILL; }
- (void)bar:(double)pct now:(double)now color:(UIColor *)c label:(NSString *)l trail:(NSString *)t {
    KDMeter *m = [[KDMeter alloc] initWithHeight:20 label:l paint:nil]; m.value = pct / 100; m.now = now; m.color = c; m.shown = _grow ? 0 : m.value; UILabel *x = [UILabel new]; x.attributedText = KDStr(t, KDText()); [x setContentHuggingPriority:999 forAxis:0]; [x setContentCompressionResistancePriority:999 forAxis:0];
    UIStackView *r = [[UIStackView alloc] initWithArrangedSubviews:@[m, x]]; r.spacing = 12; r.alignment = UIStackViewAlignmentCenter; [_body addArrangedSubview:r];
}
- (void)row:(NSString *)k value:(NSString *)v { [self text:[self s:@[[[k stringByAppendingString:@":"] stringByPaddingToLength:24 withString:@" " startingAtIndex:0], GREY, v, KDText()]]]; }
- (void)lights {   // Claude Code hangs these over the usage screen in the holidays
    NSDateComponents *d = [NSCalendar.currentCalendar components:NSCalendarUnitMonth | NSCalendarUnitDay fromDate:NSDate.date]; if (!(d.month == 12 || (d.month == 1 && d.day <= 6))) return;
    [_body addArrangedSubview:[[KDDraw alloc] initWithHeight:46 label:nil paint:^(CGSize s) {
        uint32_t C[5] = {0xF4595B, 0xFBC437, 0x3F8CF4, 0x3CC07C, 0xF873AE}; CGFloat px = 2, span = 92; [KDHex(0x858585) setFill]; for (CGFloat x = 0; x < s.width; x += px) { CGFloat y = 3 + 8 * sin(M_PI * fmod(x, span) / span); UIRectFill(CGRectMake(x, round(y / px) * px, px, px)); }
        int i = 0; for (CGFloat x = 24; x < s.width - 10; x += 46, i++) { CGFloat y = 3 + 8 * sin(M_PI * fmod(x, span) / span) + 15; UIColor *c = KDHex(C[i % 5]); for (int r = 5; r >= 1; r--) { [[c colorWithAlphaComponent:r == 1 ? 1 : .28 - r * .035] setFill]; [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x - r * 3, y - r * 3, r * 6, r * 6)] fill]; } [KDHex(0x858585) setFill]; UIRectFill(CGRectMake(x - 2, y - 7, 4, 4)); }
    }]];
}
#pragma mark Pages
- (void)redraw {
    if (!self.isViewLoaded) return; __weak typeof(self) w = self; for (UIStackView *s in @[_tabs, _body]) for (UIView *v in s.arrangedSubviews.copy) [v removeFromSuperview]; NSArray *n = @[@"Usage", @"Context", @"Stats"]; for (NSUInteger i = 0; i < n.count; i++) [_tabs addArrangedSubview:[self pill:n[i] on:(NSInteger)i == _page do:^{ w.page = i; }]];
    if (_page == 0) { [self usagePage]; if (_usage && self.view.window) _grow = NO; } else if (_page == 1) [self contextPage]; else [self statsPage];
}
- (void)limit:(NSString *)title info:(NSDictionary *)x window:(double)win {
    x = DICT(x); NSNumber *u = NUM(x[@"utilization_precise"]) ?: NUM(x[@"utilization"]) ?: NUM(x[@"percent"]); if (!u) return; double pct = u.doubleValue; NSString *rs = STRING(x[@"resets_at"]); NSDate *d = nil;
    if (rs) { NSISO8601DateFormatter *f = [NSISO8601DateFormatter new]; d = [f dateFromString:rs]; if (!d) { f.formatOptions |= NSISO8601DateFormatWithFractionalSeconds; d = [f dateFromString:rs]; } }
    double left = d ? d.timeIntervalSinceNow : -1, gone = win - left; BOOL ok = d && left > 0 && gone >= 0; if (_body.arrangedSubviews.count) [self gap:20]; [self text:KDStrB(title, KDText())];
    NSString *used = [NSString stringWithFormat:@"%.0f%% used", pct]; [self bar:pct now:ok ? gone / win : -1 color:[self heat:pct] label:[NSString stringWithFormat:@"%@, %@", title, used] trail:used]; if (!d) return;
    BOOL h24 = [[NSDateFormatter dateFormatFromTemplate:@"j" options:0 locale:NSLocale.currentLocale] rangeOfString:@"a"].location == NSNotFound; NSString *tf = h24 ? @"HH:mm" : @"h:mma"; NSDateFormatter *f = english([NSCalendar.currentCalendar isDateInToday:d] ? tf : [@"MMM d, " stringByAppendingString:tf]); f.AMSymbol = @"am"; f.PMSymbol = @"pm";
    NSString *prog = !ok ? @"" : win > 86400 ? [NSString stringWithFormat:@" · day %.0f of %.0f", floor(gone / 86400) + 1, win / 86400] : [NSString stringWithFormat:@" · %@ of %.0fh", gone < 3600 ? [NSString stringWithFormat:@"%.0fm", floor(gone / 60)] : [NSString stringWithFormat:@"%.0fh %.0fm", floor(gone / 3600), floor(fmod(gone, 3600) / 60)], win / 3600];
    [self text:KDStr([NSString stringWithFormat:@"Resets %@ (%@)%@", [f stringFromDate:d], NSTimeZone.localTimeZone.name, prog], GREY)];
}
- (void)usagePage {
    [self lights]; NSDictionary *l = DICT(_usage[@"rate_limits"]); __weak typeof(self) w = self;
    KDProvider *op = [KDModels providerOf:KDRoot.shared.chat.session.model]; if (op) { [self text:KDStr([NSString stringWithFormat:@"This chat uses %@. %@ bills it, and it doesn't count towards your Claude plan.%@", [KDRoot.shared.chat modelName], op.name, op == KDCredit.provider ? @"" : @" See their website for the cost and what is left."], KDText())]; if (op == KDCredit.provider) [self credits]; [self gap:14]; }
    if (!_usage) { [self text:KDStr(_usageError ? [@"Couldn't load usage data: " stringByAppendingString:_usageError] : @"✻ Loading usage…", _usageError ? KDRed() : GREY)]; if (!op) [self credits]; return; }
    if (l) {
        double D = 86400; [self limit:@"Current session" info:l[@"five_hour"] window:5 * 3600]; [self limit:@"Current week (all models)" info:l[@"seven_day"] window:7 * D]; [self limit:@"Current week (Opus only)" info:l[@"seven_day_opus"] window:7 * D]; [self limit:@"Current week (Sonnet only)" info:l[@"seven_day_sonnet"] window:7 * D];
        for (NSDictionary *m in ARR(l[@"model_scoped"])) if (DICT(m)) [self limit:[NSString stringWithFormat:@"Current week (%@)", STRING(m[@"display_name"]) ?: STRING(m[@"model"]) ?: @"model"] info:m window:7 * D];
        NSDictionary *x = DICT(l[@"extra_usage"]); if (x) { [self head:@"Usage credits"]; if (![x[@"is_enabled"] boolValue]) [self text:KDStr(@"Usage credits are off · /usage-credits to turn them on", GREY)]; else { NSNumber *u = NUM(x[@"utilization"]); if (u) [self bar:u.doubleValue now:-1 color:[self heat:u.doubleValue] label:@"Usage credits" trail:[NSString stringWithFormat:@"%.0f%% used", u.doubleValue]]; else [self text:KDStr(@"Usage credits are on", GREY)]; } }
        NSArray *b = ARR(DICT(l[@"seven_day_breakdown"])[@"rows"]); NSMutableArray *show = [NSMutableArray array]; for (NSDictionary *r in b) if ([NUM(r[@"percent"]) doubleValue] > 0) [show addObject:r];
        if (show.count) { [self head:@"Where this week went"]; for (NSDictionary *r in show) [self share:STRING(r[@"display_name"]) pct:[r[@"percent"] doubleValue]]; }
    } else if (!op) [self text:KDStr(@"This account has no plan limits to show.", GREY)];
    if (!op) [self credits];
    NSDictionary *bh = DICT(_usage[@"behaviors"]), *p = DICT(bh[_week ? @"week" : @"day"]);
    if (bh) {
        [self head:@"What's contributing to your usage?"]; [self text:KDStr(@"Approximate · sessions on this iPad only", GREY)]; [self pills:@[@"Last 24h", @"Last 7d"] on:_week pick:^(NSInteger i) { typeof(self) s = w; s->_week = i; [s redraw]; }]; BOOL any = NO;
        for (NSDictionary *r in ARR(p[@"recommendations"])) { any = YES; [self text:[self s:@[[NSString stringWithFormat:@"%3.0f%%  ", [NUM(r[@"pct"]) doubleValue]], FILL, STRING(r[@"title"]) ?: @"", KDText(), STRING(r[@"detail"]) ? [@" · " stringByAppendingString:r[@"detail"]] : @"", GREY]]]; }
        for (NSArray *k in @[@[@"models", @"Models"], @[@"skills", @"Top skills"], @[@"agents", @"Top subagents"], @[@"plugins", @"Top plugins"], @[@"mcp_servers", @"Top MCP servers"]]) { NSArray *a = ARR(p[k[0]]); if (!a.count) continue; any = YES; [self gap:14]; [self text:KDStr(k[1], GREY)]; for (NSDictionary *r in [a subarrayWithRange:NSMakeRange(0, MIN(5, a.count))]) [self share:modelName(STRING(r[@"name"]) ?: @"?") pct:[NUM(r[@"pct"]) doubleValue]]; }
        if (!any) [self text:KDStr(@"Nothing in this period yet.", GREY)];
    }
    NSDictionary *s = DICT(_usage[@"session"]); if (s) {
        [self head:@"This chat"]; if (!op) [self row:@"Estimated cost" value:[NSString stringWithFormat:@"$%.4f at API prices", [NUM(s[@"total_cost_usd"]) doubleValue]]]; [self row:@"Total duration (API)" value:duration([NUM(s[@"total_api_duration_ms"]) doubleValue] / 1000)]; [self row:@"Total duration (wall)" value:duration([NUM(s[@"total_duration_ms"]) doubleValue] / 1000)];
        [self row:@"Total code changes" value:[NSString stringWithFormat:@"%@ lines added, %@ lines removed", NUM(s[@"total_lines_added"]) ?: @0, NUM(s[@"total_lines_removed"]) ?: @0]]; NSDictionary *mu = DICT(s[@"model_usage"]);
        for (NSString *m in mu) { NSDictionary *u = DICT(mu[m]); long long (^g)(NSString *, NSString *) = ^long long(NSString *a, NSString *b) { return [(NUM(u[a]) ?: NUM(u[b])) longLongValue]; }; [self row:modelName(m) value:[NSString stringWithFormat:@"%@ input, %@ output, %@ cache read, %@ cache write", KDTokens(g(@"inputTokens", @"input_tokens")), KDTokens(g(@"outputTokens", @"output_tokens")), KDTokens(g(@"cacheReadInputTokens", @"cache_read_input_tokens")), KDTokens(g(@"cacheCreationInputTokens", @"cache_creation_input_tokens"))]]; }
    }
    [self gap:22]; [self text:KDStr(_usageError ? @"Couldn't refresh usage data" : [NSString stringWithFormat:@"Updated %@ · refreshes every minute", [english(@"HH:mm:ss") stringFromDate:_at ?: NSDate.date]], _usageError ? KDYellow() : KDDim())];
}
- (void)share:(NSString *)n pct:(double)p {
    KDDraw *d = [[KDDraw alloc] initWithHeight:22 label:[NSString stringWithFormat:@"%@ %.0f percent", n, p] paint:^(CGSize s) { NSDictionary *a = @{NSFontAttributeName: KDMono(KDFontSize - 1, NO), NSForegroundColorAttributeName: KDText()}; CGFloat x = MIN(210, s.width * .42), w = MAX(20, s.width - x - 60); NSMutableParagraphStyle *q = [NSMutableParagraphStyle new]; q.lineBreakMode = NSLineBreakByTruncatingTail; NSMutableDictionary *b = [a mutableCopy]; b[NSParagraphStyleAttributeName] = q; [n ?: @"?" drawInRect:CGRectMake(0, 2, x - 8, 20) withAttributes:b]; [TRACK setFill]; UIRectFill(CGRectMake(x, 6, w, 10)); [FILL setFill]; UIRectFill(CGRectMake(x, 6, w * MAX(0, MIN(1, p / 100)), 10)); [[NSString stringWithFormat:@"%.0f%%", p] drawAtPoint:CGPointMake(x + w + 10, 2) withAttributes:a]; }]; [_body addArrangedSubview:d];
}
static UIColor *category(NSDictionary *c) {
    static NSDictionary *m; if (!m) m = @{@"promptBorder": @0x888888, @"inactive": @0xA8A8A8, @"claude": @0xD77757, @"warning": @0xFFC107, @"permission": @0xB1B9F9, @"purple_FOR_SUBAGENTS_ONLY": @0x857FBD, @"cyan_FOR_SUBAGENTS_ONLY": @0x0891B2, @"green_FOR_SUBAGENTS_ONLY": @0x16A34A, @"red_FOR_SUBAGENTS_ONLY": @0xDC2626, @"blue_FOR_SUBAGENTS_ONLY": @0x2563EB, @"yellow_FOR_SUBAGENTS_ONLY": @0xCA8A04, @"orange_FOR_SUBAGENTS_ONLY": @0xEA580C, @"pink_FOR_SUBAGENTS_ONLY": @0xDB2777};
    NSNumber *v = m[STRING(c[@"color"]) ?: @""]; return [c[@"color"] isEqual:@"claude"] ? KDClaudeOr(0xD77757) : v ? KDHex(v.unsignedIntValue) : KDHex(0xA8A8A8);
}
/// One square of the grid: a stack of two discs, one disc when it is only partly used, corners when free, a crossed box for the buffer.
static void piece(CGRect r, NSString *kind, UIColor *c, double full) {
    CGFloat t = MAX(1, round(r.size.width / 11)), W = r.size.width, H = r.size.height, x = r.origin.x, y = r.origin.y; [c setFill]; [c setStroke];
    if ([kind isEqual:@"free"]) { c = [GREY colorWithAlphaComponent:.55]; [c setFill]; CGFloat k = round(W * .3); for (int i = 0; i < 4; i++) { CGFloat cx = i % 2 ? x + W - k : x, cy = i / 2 ? y + H - t : y; UIRectFill(CGRectMake(cx, cy, k, t)); UIRectFill(CGRectMake(i % 2 ? x + W - t : x, i / 2 ? y + H - k : y, t, k)); } return; }
    if ([kind isEqual:@"buffer"]) { UIBezierPath *p = [UIBezierPath bezierPathWithRect:CGRectInset(r, t / 2, t / 2)]; [p moveToPoint:CGPointMake(x + W * .25, y + H * .25)]; [p addLineToPoint:CGPointMake(x + W * .75, y + H * .75)]; [p moveToPoint:CGPointMake(x + W * .75, y + H * .25)]; [p addLineToPoint:CGPointMake(x + W * .25, y + H * .75)]; p.lineWidth = t; [[GREY colorWithAlphaComponent:.8] setStroke]; [p stroke]; return; }
    CGFloat h = H * .42; NSInteger n = full < .75 ? 1 : 2; for (NSInteger i = 0; i < n; i++) { CGRect e = CGRectMake(x, y + H - h - i * H * .4 - (n == 1 ? H * .2 : H * .05), W, h); UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:e cornerRadius:h / 2]; [c setFill]; [p fill]; if (i) { [KDBg() setStroke]; p.lineWidth = t; [p stroke]; } }
}
- (void)contextPage {
    if (!_context) { [self text:KDStr(_ctxError ? [@"Couldn't load the context: " stringByAppendingString:_ctxError] : @"✻ Loading context…", _ctxError ? KDRed() : GREY)]; return; }
    NSArray<NSArray *> *g = ARR(_context[@"gridRows"]); NSArray *cats = [ARR(_context[@"categories"]) sortedArrayWithOptions:NSSortStable usingComparator:^(id a, id b) { return [@([a[@"kind"] isEqual:@"buffer"]) compare:@([b[@"kind"] isEqual:@"buffer"])]; }]; NSMutableDictionary *kind = [NSMutableDictionary dictionary]; for (NSDictionary *c in cats) if (STRING(c[@"name"])) kind[c[@"name"]] = STRING(c[@"kind"]) ?: @"used"; double max = MAX(1, [NUM(_context[@"maxTokens"]) doubleValue]); NSString *model = STRING(_context[@"model"]);
    [self text:KDStrB(@"Context usage", KDText())]; [self text:[self s:@[model ? [modelName(model) stringByAppendingString:@"  "] : @"", KDText(), [NSString stringWithFormat:@"%@/%@ tokens (%@%%)", KDTokens([NUM(_context[@"totalTokens"]) longLongValue]), KDTokens(max), NUM(_context[@"percentage"]) ?: @0], GREY]]]; [self gap:16];
    NSUInteger cols = ARR(g.firstObject).count, rows = g.count; CGFloat avail = MIN(860, (_width ?: 700) - 36); BOOL wide = avail >= 600; CGFloat cell = cols ? floor(MIN(24, (wide ? avail * .56 : avail) / cols)) : 0;
    KDDraw *grid = [[KDDraw alloc] initWithHeight:rows * cell label:[NSString stringWithFormat:@"%@ percent of the context is used", _context[@"percentage"]] paint:^(CGSize s) { for (NSUInteger y = 0; y < rows; y++) { NSArray *R = ARR(g[y]); for (NSUInteger x = 0; x < R.count; x++) { NSDictionary *q = DICT(R[x]); piece(CGRectInset(CGRectMake(x * cell, y * cell, cell, cell), 3, 3), kind[STRING(q[@"categoryName"]) ?: @""] ?: @"used", category(q), NUM(q[@"squareFullness"]) ? [q[@"squareFullness"] doubleValue] : 1); } } }]; [grid.widthAnchor constraintEqualToConstant:cols * cell].active = YES;
    UIStackView *leg = [UIStackView new]; leg.axis = UILayoutConstraintAxisVertical; leg.spacing = 5; void (^line)(NSAttributedString *, NSDictionary *) = ^(NSAttributedString *t, NSDictionary *c) { UILabel *l = [UILabel new]; l.numberOfLines = 0; l.attributedText = t; if (!c) { [leg addArrangedSubview:l]; return; } NSString *k = STRING(c[@"kind"]) ?: @"used"; UIColor *col = category(c); KDDraw *ic = [[KDDraw alloc] initWithHeight:16 label:nil paint:^(CGSize s) { piece(CGRectMake(1, 1, 14, 14), k, col, 1); }]; [ic.widthAnchor constraintEqualToConstant:16].active = YES; UIStackView *r = [[UIStackView alloc] initWithArrangedSubviews:@[ic, l]]; r.spacing = 8; r.alignment = UIStackViewAlignmentCenter; [leg addArrangedSubview:r]; };
    line(KDStr(@"Estimated tokens by category", GREY), nil); NSMutableArray *later = [NSMutableArray array];
    for (NSDictionary *c in cats) { long long t = [NUM(c[@"tokens"]) longLongValue]; if ([c[@"kind"] isEqual:@"deferred"]) { [later addObject:c]; continue; } double p = t / max * 100; line([self s:@[[STRING(c[@"name"]) ?: @"?" stringByAppendingString:@": "], KDText(), [NSString stringWithFormat:p > 0 && p < 9.95 && fabs(p - round(p)) > .05 ? @"%@ (%.1f%%)" : @"%@ (%.0f%%)", KDTokens(t), p], GREY]], c); }
    UIStackView *both = [[UIStackView alloc] initWithArrangedSubviews:@[grid, leg]]; both.axis = wide ? UILayoutConstraintAxisHorizontal : UILayoutConstraintAxisVertical; both.alignment = wide ? UIStackViewAlignmentTop : UIStackViewAlignmentLeading; both.spacing = 24; [_body addArrangedSubview:both];
    if (later.count) { [self head:@"Loaded only when needed"]; for (NSDictionary *c in later) [self text:[self s:@[[[STRING(c[@"name"]) stringByReplacingOccurrencesOfString:@" (deferred)" withString:@""] stringByAppendingString:@": "], KDText(), KDTokens([NUM(c[@"tokens"]) longLongValue]), GREY]]]; }
    NSArray *mf = ARR(_context[@"memoryFiles"]); if (mf.count) { [self head:@"Memory files"]; for (NSDictionary *f in mf) if (STRING(f[@"path"])) [self text:[self s:@[[KDShortPath(f[@"path"]) stringByAppendingString:@": "], KDText(), KDTokens([NUM(f[@"tokens"]) longLongValue]), GREY]]]; }
    __weak typeof(self) w = self; [self gap:22]; UIStackView *act = [[UIStackView alloc] initWithArrangedSubviews:@[KDButton(@"/compact", KDBlue(), ^{ [KDRoot.shared show:@"chat"]; [KDRoot.shared.chat insert:@"/compact"]; }), KDButton(@"refresh", KDText(), ^{ [w load]; }), [UIView new]]]; act.spacing = 8; [_body addArrangedSubview:act];
}
- (void)statsPage {
    if (!_stats) { [self text:KDStr(@"✻ Loading your Claude Code stats…", GREY)]; [self loadStats]; return; } if (!_stats.rows.count) { [self text:KDStr(@"No stats yet\nStats appear after your first conversation", GREY)]; return; }
    NSDictionary *days = _stats.days; NSCalendar *cal = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian]; NSDateFormatter *key = english(@"yyyy-MM-dd"), *mon = english(@"MMM"); NSDate *today = [cal startOfDayForDate:NSDate.date]; __weak typeof(self) w = self;
    NSArray *vals = [days.allValues sortedArrayUsingSelector:@selector(compare:)]; double top = [vals.lastObject doubleValue]; CGFloat avail = MIN(860, (_width ?: 700) - 36), left = 40; NSInteger weeks = 53; CGFloat cell = floor((avail - left) / weeks); if (cell < 9) { cell = 9; weeks = (avail - left) / cell; } CGFloat c = cell; NSInteger N = weeks;
    UIColor *(^shade)(double) = ^(double v) { double f = top ? v / top : 0; return [KDClaudeOr(0xDA7756) colorWithAlphaComponent:f > .75 ? 1 : f > .5 ? .75 : f > .25 ? .5 : .3]; };
    NSInteger wd = [cal component:NSCalendarUnitWeekday fromDate:today] - 1; NSDate *start = [cal dateByAddingUnit:NSCalendarUnitDay value:-(wd + 7 * (N - 1)) toDate:today options:0];
    [_body addArrangedSubview:[[KDDraw alloc] initWithHeight:22 + 7 * c + 26 label:@"Activity over the last year" paint:^(CGSize s) {
        NSDictionary *a = @{NSFontAttributeName: KDMono(11, NO), NSForegroundColorAttributeName: GREY}; NSInteger lastM = -1; CGFloat lastX = -100;
        for (NSInteger i = 0; i < N * 7; i++) { NSDate *d = [cal dateByAddingUnit:NSCalendarUnitDay value:i toDate:start options:0]; if ([d compare:today] == NSOrderedDescending) break; CGFloat x = left + (i / 7) * c, y = 22 + (i % 7) * c; if (i % 7 == 0) { NSInteger m = [cal component:NSCalendarUnitMonth fromDate:d]; NSInteger soon = [cal component:NSCalendarUnitMonth fromDate:[cal dateByAddingUnit:NSCalendarUnitDay value:21 toDate:d options:0]]; if (m != lastM && (i || soon == m) && x - lastX > 30 && x + 22 < s.width) { [[mon stringFromDate:d] drawAtPoint:CGPointMake(x, 2) withAttributes:a]; lastX = x; } lastM = m; }
            NSNumber *v = days[[key stringFromDate:d]]; if (v) { [shade(v.doubleValue) setFill]; UIRectFill(CGRectInset(CGRectMake(x, y, c, c), 1, 1)); } else { [KDHex(0x555555) setFill]; UIRectFill(CGRectMake(x + c / 2 - 1, y + c / 2 - 1, 2, 2)); } }
        [@[@"", @"Mon", @"", @"Wed", @"", @"Fri", @""] enumerateObjectsUsingBlock:^(NSString *t, NSUInteger i, BOOL *z) { [t drawAtPoint:CGPointMake(8, 22 + i * c + (c - 13) / 2) withAttributes:a]; }];
        CGFloat y = 22 + 7 * c + 9, x = left; [@"Less" drawAtPoint:CGPointMake(x, y) withAttributes:a]; x += 36; for (int i = 1; i <= 4; i++, x += 16) { [shade(top * (i * .25)) setFill]; UIRectFill(CGRectMake(x, y + 1, 12, 12)); } [@"More" drawAtPoint:CGPointMake(x + 4, y) withAttributes:a]; }]];
    [self gap:14]; [self pills:@[@"All time", @"Last 7 days", @"Last 30 days"] on:_range pick:^(NSInteger i) { typeof(self) s = w; s->_range = i; [s redraw]; }];
    NSInteger span = _range == 1 ? 7 : _range == 2 ? 30 : 0; NSString *from = span ? [key stringFromDate:[cal dateByAddingUnit:NSCalendarUnitDay value:1 - span toDate:today options:0]] : @""; long long T[4] = {0}; NSMutableDictionary *models = [NSMutableDictionary dictionary]; NSMutableSet *ses = [NSMutableSet set];
    for (NSDictionary *r in _stats.rows) { if ([r[@"day"] compare:from] == NSOrderedAscending) continue; long long v[4] = {[r[@"in"] longLongValue], [r[@"out"] longLongValue], [r[@"read"] longLongValue], [r[@"write"] longLongValue]}, n = 0; for (int i = 0; i < 4; i++) { T[i] += v[i]; n += v[i]; } models[r[@"model"]] = @([models[r[@"model"]] longLongValue] + n); [ses addObject:r[@"session"]]; }
    long long all = T[0] + T[1] + T[2] + T[3]; NSArray *mk = [models keysSortedByValueUsingComparator:^(id a, id b) { return [b compare:a]; }]; NSMutableArray *dk = [NSMutableArray array]; for (NSString *d in days) if ([d compare:from] != NSOrderedAscending) [dk addObject:d]; [dk sortUsingSelector:@selector(compare:)]; if (!dk.count) { [self text:KDStr(@"Nothing in this period.", GREY)]; return; }
    NSInteger best = 0, run = 0; NSDate *prev = nil; NSString *busy = dk[0]; for (NSString *d in dk) { NSDate *x = [key dateFromString:d]; run = prev && [cal components:NSCalendarUnitDay fromDate:prev toDate:x options:0].day == 1 ? run + 1 : 1; best = MAX(best, run); prev = x; if ([days[d] longLongValue] > [days[busy] longLongValue]) busy = d; } NSInteger gap = [cal components:NSCalendarUnitDay fromDate:prev toDate:today options:0].day, cur = gap <= 1 ? run : 0, total = span ?: [cal components:NSCalendarUnitDay fromDate:[key dateFromString:dk[0]] toDate:today options:0].day + 1;
    NSString *(^dd)(NSInteger) = ^(NSInteger n) { return [NSString stringWithFormat:@"%ld %@", (long)n, n == 1 ? @"day" : @"days"]; }; UIColor *O = KDClaudeOr(0xD77757); void (^kv)(NSString *, NSString *) = ^(NSString *k, NSString *v) { [w text:[w s:@[[[k stringByAppendingString:@":"] stringByPaddingToLength:19 withString:@" " startingAtIndex:0], KDText(), v, O]]]; }; [self gap:14];
    kv(@"Favorite model", modelName(mk[0])); kv(@"Total tokens", KDTokens(all)); kv(@"Sessions", @(ses.count).stringValue); kv(@"Active days", [NSString stringWithFormat:@"%lu/%ld", (unsigned long)dk.count, (long)total]); kv(@"Most active day", [english(@"MMM d") stringFromDate:[key dateFromString:busy]]); kv(@"Longest streak", dd(best)); kv(@"Current streak", dd(cur));
    [self text:KDStr([NSString stringWithFormat:@"Input %@ · Output %@ · Cache read %@ · Cache write %@", KDTokens(T[0]), KDTokens(T[1]), KDTokens(T[2]), KDTokens(T[3])], GREY)];
    [self head:@"Models"]; for (NSString *m in mk) [self share:modelName(m) pct:all ? 100. * [models[m] longLongValue] / all : 0]; [self gap:16]; [self text:KDStr(@"Counted from the conversations saved on this iPad.", KDDim())];
}
@end
