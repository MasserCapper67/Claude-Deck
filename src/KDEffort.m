#import "KDEffort.h"
#import "KDTheme.h"
// Colours, positions and timing were recorded from the real /effort screen (2.1.358): see tests/record.
static const uint32_t RAINBOW[7] = {0xEB5F57, 0xF58B57, 0xFAC35F, 0x91C882, 0x82AADC, 0x9B82C8, 0xC882B4};
#define KD_GREY KDHex(0xA8A8A8)
UIColor *KDEffortColor(NSString *l) {
    NSDictionary *c = @{@"low": @0xFFC107, @"medium": @0x4EBA65, @"high": @0xB1B9F9, @"xhigh": @0xAF87FF, @"max": @0xC882B4, @"ultracode": @0xAF87FF};
    return c[l ?: @""] ? KDHex([c[l] unsignedIntValue]) : KDText();
}
NSAttributedString *KDEffortText(NSString *t, NSString *l, UIFont *f, NSInteger step) {
    NSMutableAttributedString *s = [[NSMutableAttributedString alloc] initWithString:t attributes:@{NSFontAttributeName: f, NSForegroundColorAttributeName: KDEffortColor(l)}];
    NSInteger n = t.length;
    if ([l isEqual:@"max"]) for (NSInteger i = 0; i < n; i++) [s addAttribute:NSForegroundColorAttributeName value:KDHex(RAINBOW[(i + MAX(0, step)) % 7]) range:NSMakeRange(i, 1)];
    else if (step >= 0 && ([l isEqual:@"xhigh"] || [l isEqual:@"ultracode"])) { NSInteger p = step % (n + 4); if (p < n) [s addAttribute:NSForegroundColorAttributeName value:KDHex(0xD0B4FF) range:NSMakeRange(p, 1)]; }
    return s;
}

@interface KDEffortSlider : UIControl
@property (nonatomic) NSArray<NSString *> *levels; @property (nonatomic) NSInteger index, step; @property (copy) void (^onPick)(void);
@end
@implementation KDEffortSlider { CGFloat _drag; NSInteger _from; }
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) { _drag = -1; _index = -1; self.backgroundColor = UIColor.clearColor; self.contentMode = UIViewContentModeRedraw; self.isAccessibilityElement = YES; self.accessibilityLabel = @"Effort"; self.accessibilityTraits = UIAccessibilityTraitAdjustable; }
    return self;
}
- (CGSize)intrinsicContentSize { return CGSizeMake(UIViewNoIntrinsicMetric, 84); }
- (void)setIndex:(NSInteger)i { _index = i; self.accessibilityValue = i >= 0 ? _levels[i] : @"default"; [self setNeedsDisplay]; }
- (void)setStep:(NSInteger)s { _step = s; [self setNeedsDisplay]; }
- (CGFloat)inset { return 24; }
- (CGFloat)xFor:(NSInteger)i { CGFloat w = self.bounds.size.width - 2 * self.inset; return self.inset + (_levels.count > 1 ? w * i / (_levels.count - 1) : w / 2); }
- (NSInteger)near:(CGFloat)x { NSInteger b = 0; for (NSInteger i = 1; i < (NSInteger)_levels.count; i++) if (fabs([self xFor:i] - x) < fabs([self xFor:b] - x)) b = i; return b; }
- (void)drawRect:(CGRect)r {
    UIFont *f = KDMono(13, NO); CGFloat W = self.bounds.size.width, y = 42; NSDictionary *a = @{NSFontAttributeName: f, NSForegroundColorAttributeName: KDText()};
    [@"Faster" drawAtPoint:CGPointMake(3, 4) withAttributes:a]; NSString *sm = @"Smarter"; [sm drawAtPoint:CGPointMake(W - 3 - [sm sizeWithAttributes:a].width, 4) withAttributes:a];
    CGFloat x = _drag >= 0 ? _drag : _index >= 0 ? [self xFor:_index] : -100, gap = 13;   // the marker replaces a piece of the line, as in the terminal
    [KD_GREY setFill]; if (x < 0) UIRectFill(CGRectMake(3, y, W - 6, 1.5)); else { UIRectFill(CGRectMake(3, y, MAX(0, x - gap - 3), 1.5)); UIRectFill(CGRectMake(x + gap, y, MAX(0, W - 3 - x - gap), 1.5)); }
    if (x >= 0) { UIBezierPath *p = [UIBezierPath bezierPath]; [p moveToPoint:CGPointMake(x, y - 9)]; [p addLineToPoint:CGPointMake(x + 10, y + 8)]; [p addLineToPoint:CGPointMake(x - 10, y + 8)]; [p closePath]; [KDText() setFill]; [p fill]; }
    for (NSInteger i = 0; i < (NSInteger)_levels.count; i++) {
        NSString *l = _levels[i]; NSAttributedString *s = i == _index ? KDEffortText(l, l, KDMono(14, YES), _step) : [[NSAttributedString alloc] initWithString:l attributes:@{NSFontAttributeName: KDMono(14, NO), NSForegroundColorAttributeName: KD_GREY}];
        CGFloat w = s.size.width; [s drawAtPoint:CGPointMake(MAX(0, MIN(W - w, [self xFor:i] - w / 2)), 60)];
    }
}
- (void)dragTo:(CGFloat)x { _drag = MAX([self xFor:0], MIN([self xFor:_levels.count - 1], x)); NSInteger n = [self near:_drag]; if (n != _index) { self.index = n; [self sendActionsForControlEvents:UIControlEventValueChanged]; } [self setNeedsDisplay]; }
- (void)finish { _drag = -1; [self setNeedsDisplay]; if (_index != _from && _onPick) _onPick(); }
- (BOOL)beginTrackingWithTouch:(UITouch *)t withEvent:(UIEvent *)e { _from = _index; [self dragTo:[t locationInView:self].x]; return YES; }
- (BOOL)continueTrackingWithTouch:(UITouch *)t withEvent:(UIEvent *)e { [self dragTo:[t locationInView:self].x]; return YES; }
- (void)endTrackingWithTouch:(UITouch *)t withEvent:(UIEvent *)e { [self finish]; }
- (void)cancelTrackingWithEvent:(UIEvent *)e { _drag = -1; self.index = _from; [self sendActionsForControlEvents:UIControlEventValueChanged]; }
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g { return NO; }   // a sheet must not steal the drag
- (void)nudge:(NSInteger)d { _from = _index; NSInteger n = _index < 0 ? 0 : MAX(0, MIN((NSInteger)_levels.count - 1, _index + d)); if (n == _index) return; self.index = n; [self sendActionsForControlEvents:UIControlEventValueChanged]; [self finish]; }
- (void)accessibilityIncrement { [self nudge:1]; }
- (void)accessibilityDecrement { [self nudge:-1]; }
@end

@implementation KDEffortVC { NSArray *_levels; KDEffortSlider *_slider; UIButton *_ultra; UILabel *_note; UIStackView *_row, *_all; NSTimer *_timer; NSInteger _step; }
- (instancetype)initWithLevels:(NSArray *)l level:(NSString *)v ultracode:(BOOL)on { if ((self = [super init])) { _levels = l; _level = [v copy]; _ultracode = on; self.preferredContentSize = CGSizeMake(580, 232); } return self; }
- (void)viewDidLoad {
    [super viewDidLoad]; __weak typeof(self) w = self; self.view.backgroundColor = KDPanel(); self.view.tintColor = KDOrange();
    UIView *rule = [UIView new]; rule.backgroundColor = KDText(); UILabel *t = [UILabel new]; t.text = @"Effort"; t.font = KDMono(16, YES); t.textColor = KDText();
    _slider = [KDEffortSlider new]; _slider.levels = _levels; _slider.onPick = ^{ typeof(self) s = w; if (s.onLevel) s.onLevel(s.level); }; [_slider addAction:[UIAction actionWithHandler:^(UIAction *a) { [w moved]; }] forControlEvents:UIControlEventValueChanged];
    _ultra = KDButton(@"Ultracode  off", KDText(), ^{ [w toggle]; }); _ultra.accessibilityLabel = @"Ultracode";
    _note = [UILabel new]; _note.numberOfLines = 0; _note.font = KDMono(12, NO); _note.textColor = KDDim();
    _row = [[UIStackView alloc] initWithArrangedSubviews:@[_slider, _ultra]]; _row.spacing = 22; _row.alignment = UIStackViewAlignmentCenter; [_ultra setContentHuggingPriority:999 forAxis:0]; [_ultra setContentCompressionResistancePriority:999 forAxis:0];
    _all = [[UIStackView alloc] initWithArrangedSubviews:@[t, _row, _note]]; _all.axis = UILayoutConstraintAxisVertical; _all.spacing = 12;
    for (UIView *v in @[rule, _all]) { v.translatesAutoresizingMaskIntoConstraints = NO; [self.view addSubview:v]; } UILayoutGuide *g = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[[rule.topAnchor constraintEqualToAnchor:g.topAnchor], [rule.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor], [rule.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor], [rule.heightAnchor constraintEqualToConstant:2],
        [_all.topAnchor constraintEqualToAnchor:g.topAnchor constant:16], [_all.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:18], [_all.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-18]]];
    [self show];
}
- (void)viewWillLayoutSubviews { [super viewWillLayoutSubviews]; BOOL narrow = self.view.bounds.size.width < 500; UILayoutConstraintAxis x = narrow ? UILayoutConstraintAxisVertical : UILayoutConstraintAxisHorizontal; if (_row.axis != x) { _row.axis = x; _row.alignment = narrow ? UIStackViewAlignmentFill : UIStackViewAlignmentCenter; } }
- (void)viewDidLayoutSubviews { [super viewDidLayoutSubviews]; CGFloat h = [_all systemLayoutSizeFittingSize:CGSizeMake(_all.bounds.size.width, 0) withHorizontalFittingPriority:1000 verticalFittingPriority:50].height + 34; if (h > 60 && fabs(h - self.preferredContentSize.height) > 1) self.preferredContentSize = CGSizeMake(580, h); }
- (void)viewDidAppear:(BOOL)a { [super viewDidAppear:a]; [self becomeFirstResponder]; }
- (void)viewDidDisappear:(BOOL)a { [super viewDidDisappear:a]; [_timer invalidate]; _timer = nil; }
- (void)dealloc { [_timer invalidate]; }
- (void)setLevel:(NSString *)l { _level = [l copy]; if (self.isViewLoaded) [self show]; }
- (void)setUltracode:(BOOL)u { _ultracode = u; if (self.isViewLoaded) [self show]; }
- (void)moved { _level = [_levels[_slider.index] copy]; [self show]; }
- (void)toggle { self.ultracode = !_ultracode; if (_onUltracode) _onUltracode(_ultracode); }
- (void)show {
    NSUInteger i = [_levels indexOfObject:_level ?: @""]; NSInteger n = i == NSNotFound ? -1 : (NSInteger)i; if (_slider.index != n) _slider.index = n;
    BOOL max = [_level isEqual:@"max"]; NSMutableAttributedString *s = [NSMutableAttributedString new]; void (^add)(NSString *, UIColor *) = ^(NSString *t, UIColor *c) { [s appendAttributedString:[[NSAttributedString alloc] initWithString:[s.length ? @"\n" : @"" stringByAppendingString:t] attributes:@{NSFontAttributeName: KDMono(12, NO), NSForegroundColorAttributeName: c}]]; };
    if (_ultracode) add(@"Ultracode: dynamic workflows on every task. Runs many agents, so it uses your limits much faster.", KD_GREY);
    if (max) add(@"May use excessive tokens resulting in long response times or overthinking. Use sparingly for the hardest tasks.", KD_GREY);
    add(max && _ultracode ? @"Both apply to this chat only." : max ? @"Max applies to this chat only." : _ultracode ? @"The level is kept for new chats. Ultracode applies to this chat only." : @"Applies right away, and is kept for new chats.", KDDim()); _note.attributedText = s;
    BOOL move = (_ultracode || max || [_level isEqual:@"xhigh"]) && !UIAccessibilityIsReduceMotionEnabled();
    if (move && !_timer) { __weak typeof(self) w = self; _timer = [NSTimer timerWithTimeInterval:.1 repeats:YES block:^(NSTimer *t) { typeof(self) s = w; if (!s) { [t invalidate]; return; } s->_step++; [s paint]; }]; [NSRunLoop.mainRunLoop addTimer:_timer forMode:NSRunLoopCommonModes]; } else if (!move) { [_timer invalidate]; _timer = nil; }
    [self paint]; [self.view setNeedsLayout];
}
- (void)paint {
    NSInteger st = _timer ? _step : -1; if (_slider.step != st) _slider.step = st;
    UIButtonConfiguration *c = _ultra.configuration; NSAttributedString *t;
    if (_ultracode) t = KDEffortText(@"Ultracode  on ", @"ultracode", KDMono(13, YES), st);
    else { NSMutableAttributedString *m = [[NSMutableAttributedString alloc] initWithString:@"Ultracode  off" attributes:@{NSFontAttributeName: KDMono(13, NO), NSForegroundColorAttributeName: KDText()}]; [m addAttribute:NSForegroundColorAttributeName value:KD_GREY range:NSMakeRange(11, 3)]; t = m; }
    if ([c.attributedTitle isEqual:t]) return;
    c.titleTextAttributesTransformer = nil; c.attributedTitle = t; c.background.strokeColor = _ultracode ? KDEffortColor(@"ultracode") : KDLine(); _ultra.configuration = c; _ultra.accessibilityValue = _ultracode ? @"on" : @"off";
}
#pragma mark Hardware keyboard
- (BOOL)canBecomeFirstResponder { return YES; }
- (NSArray<UIKeyCommand *> *)keyCommands {
    NSMutableArray *a = [NSMutableArray array];
    for (NSArray *k in @[@[UIKeyInputLeftArrow, @"left"], @[UIKeyInputRightArrow, @"right"], @[@"\t", @"toggle"], @[@"\r", @"shut"], @[UIKeyInputEscape, @"shut"]]) { UIKeyCommand *c = [UIKeyCommand keyCommandWithInput:k[0] modifierFlags:0 action:NSSelectorFromString(k[1])]; c.wantsPriorityOverSystemBehavior = YES; [a addObject:c]; }
    return a;
}
- (void)left { [_slider nudge:-1]; }
- (void)right { [_slider nudge:1]; }
- (void)shut { [self dismissViewControllerAnimated:YES completion:nil]; }
- (BOOL)accessibilityPerformEscape { [self shut]; return YES; }
@end
