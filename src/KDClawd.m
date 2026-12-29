#import "KDClawd.h"
#import "KDTheme.h"
#import "KDMascots.h"
// Upper case B marks a closed eye: a black line in the lower quarter of an orange cell.
#define FEET @" ▝▝   ▝▝ "
static NSArray *P(NSString *a, NSString *b, NSString *c) { return @[a, b, c]; }
static NSArray *stand(void) { return P(@" ▐▛███▛█ ", @"▝▜██████▀", FEET); }
static NSArray *blink(void) { return P(@" ▐B███B█ ", @"▝▜██████▀", FEET); }
static NSArray *crouch(void) { return P(@"         ", @" ▐▛███▛█ ", @"·▜██████·"); }
static NSArray *dust(void) { return P(@"         ", @" ▐▛███▛█ ", @"~▜██████~"); }
static NSArray *armsUp(void) { return P(@"▗▟▛███▛█▄", @" ▜██████▘", FEET); }
static NSArray *armsUpBlink(void) { return P(@"▗▟B███B█▄", @" ▜██████▘", FEET); }
static NSArray *dustBlink(void) { return P(@"         ", @" ▐B███B█ ", @"~▜██████~"); }
static NSArray *leap(void) { return P(@"▗▟▛███▛█▄", @" ▜██████▘", @" ▝▝▁▁▁▝▝ "); }
static NSArray *turnA(void) { return P(@"  ▐█▛█▜  ", @"  ▐████  ", @"  ▝▝▁▝▝  "); }
static NSArray *side(void) { return P(@"   ▐██   ", @"   ▐██   ", @"   ▝▁▝   "); }
static NSArray *backTurn(void) { return P(@"  ▐████  ", @"  ▐████  ", @"  ▝▝▁▝▝  "); }
static NSArray *back(void) { return P(@" ▐██████ ", @"▝▜██████▀", @" ▝▝ ▁ ▝▝ "); }
static NSArray *turnB(void) { return P(@"  ▐▜▛██  ", @"  ▐████  ", @"  ▝▝▁▝▝  "); }
static NSArray *walkL(void) { return P(@" ▐▛███▛█ ", @"▝▜██████▀", @" ▝▝      "); }
static NSArray *walkR(void) { return P(@" ▐▛███▛█ ", @"▝▜██████▀", @"      ▝▝ "); }
static NSArray *slideL(void) { return P(@" ▐█▟███▟ ", @"▝▜██████▀", @" ▝▝      "); }
static NSArray *slideR(void) { return P(@" ▐█▟███▟ ", @"▝▜██████▀", @"      ▝▝ "); }
static NSArray *lookL(void) { return P(@" ▐▟███▟█ ", @"▝▜██████▀", FEET); }
static NSArray *lookR(void) { return P(@" ▐█▟███▟ ", @"▝▜██████▀", FEET); }
static NSArray *drop1(void) { return P(FEET, @"         ", @"         "); }
static NSArray *drop2(void) { return P(@" ▜██████▘", FEET, @"         "); }
static NSArray *spin1(void) { return P(@" ▐█▜██▛█ ", @"▝▜██████▀", FEET); }
static NSArray *spin2(void) { return P(@"  █▛██▛▌ ", @" ▝█████▛ ", @"  ▘▘  ▘▘ "); }
static NSArray *spin3(void) { return P(@"  ▐█▛█▜  ", @"  ▐████  ", @"  ▝▝ ▝▝  "); }
static NSArray *spin4(void) { return P(@"   ██▛▌  ", @"   ███▌  ", @"   ▘  ▘  "); }
static NSArray *spin5(void) { return P(@"  ▐████  ", @"  ▐████  ", @"  ▝▝ ▝▝  "); }
static NSArray *spin6(void) { return P(@" ▐██████ ", @"▝▜██████▀", FEET); }
static NSArray *spin7(void) { return P(@"  ▐▜▛██  ", @"  ▐████  ", @"  ▝▝ ▝▝  "); }

@interface KDFlake : NSObject @property double x, y, speed, drift; @property NSString *glyph; @end
@implementation KDFlake @end

@implementation KDClawdHeader {
    UILabel *_label; NSArray<NSArray *> *_queue; NSUInteger _at; NSTimer *_timer, *_snowTimer; NSArray *_pose; NSInteger _dx, _dy; BOOL _entered; CFAbsoluteTime _nextBlink; NSMutableArray<KDFlake *> *_flakes;
}
+ (NSArray *)poses { return @[stand(), blink(), crouch(), dust(), armsUp(), armsUpBlink(), dustBlink(), leap(), turnA(), side(), backTurn(), back(), turnB(), walkL(), walkR(), slideL(), slideR(), lookL(), lookR(), drop1(), drop2(), spin1(), spin2(), spin3(), spin4(), spin5(), spin6(), spin7()]; }
+ (BOOL)snow {   // seasonal, like the original; /snow switches it
    id v = [NSUserDefaults.standardUserDefaults objectForKey:@"snow"]; if (v) return [v boolValue];
    return [NSCalendar.currentCalendar component:NSCalendarUnitMonth fromDate:NSDate.date] == 12;
}
+ (void)setSnow:(BOOL)on { [NSUserDefaults.standardUserDefaults setBool:on forKey:@"snow"]; [NSNotificationCenter.defaultCenter postNotificationName:@"KDSnow" object:nil]; }
+ (void)drawPose:(NSArray<NSString *> *)rows at:(CGPoint)o cell:(CGFloat)w {
    UIColor *skin = KDHex(0xD77757); CGFloat h = w * 2;
    [rows enumerateObjectsUsingBlock:^(NSString *row, NSUInteger r, BOOL *stop) {
        for (NSUInteger c = 0; c < row.length; c++) {
            unichar k = [row characterAtIndex:c]; CGRect cell = CGRectMake(o.x + c * w, o.y + r * h, w, h); int q = 0;   // bits: 1 top left, 2 top right, 4 bottom left, 8 bottom right
            void (^fill)(UIColor *, CGRect) = ^(UIColor *col, CGRect f) { [col setFill]; UIRectFill(f); };
            switch (k) {
                case L'█': q = 15; break; case L'▛': q = 7; break; case L'▜': q = 11; break; case L'▟': q = 14; break; case L'▙': q = 13; break; case L'▐': q = 10; break; case L'▌': q = 5; break;
                case L'▀': q = 3; break; case L'▄': q = 12; break; case L'▘': q = 1; break; case L'▝': q = 2; break; case L'▖': q = 4; break; case L'▗': q = 8; break;
                case L'B': fill(skin, cell); fill(UIColor.blackColor, CGRectMake(cell.origin.x, cell.origin.y + h * .75, w, h * .25)); break;
                case L'▁': fill([KDDim() colorWithAlphaComponent:.6], CGRectMake(cell.origin.x, cell.origin.y + h * .875, w, h * .125)); break;
                case L'·': [KDDim() setFill]; [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(cell.origin.x + w * .3, cell.origin.y + h * .5, w * .4, w * .4)] fill]; break;
                case L'~': { UIBezierPath *p = [UIBezierPath bezierPath]; CGFloat y = cell.origin.y + h * .6; [p moveToPoint:CGPointMake(cell.origin.x + w * .1, y)]; [p addCurveToPoint:CGPointMake(cell.origin.x + w * .9, y) controlPoint1:CGPointMake(cell.origin.x + w * .4, y - w * .6) controlPoint2:CGPointMake(cell.origin.x + w * .6, y + w * .6)]; p.lineWidth = MAX(1, w * .15); [KDDim() setStroke]; [p stroke]; break; }
                default: break;
            }
            if (!q) continue;
            for (int b = 0; b < 4; b++) if (q & (1 << b)) fill(skin, CGRectMake(cell.origin.x + (b & 1) * w / 2, cell.origin.y + (b >> 1) * h / 2, w / 2, h / 2));
            if (k == L'▛' && c > 1 && r < 2 && c + 1 < row.length && [row characterAtIndex:c + 1] != ' ') fill(UIColor.blackColor, CGRectMake(cell.origin.x + w / 2, cell.origin.y + h / 2, w / 2, h / 2)); // eye
        }
    }];
}
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.backgroundColor = UIColor.clearColor; self.opaque = NO; self.contentMode = UIViewContentModeRedraw; self.clipsToBounds = YES; _look = KDLook.claude; _pose = stand(); _label = [UILabel new]; _label.numberOfLines = 3; [self addSubview:_label];
        [self addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(hop)]]; self.isAccessibilityElement = YES;
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(resume) name:@"KDSnow" object:nil];
    }
    return self;
}
- (BOOL)clawd { return [_look.mascot isEqual:@"clawd"]; }
- (NSArray *)rest { return self.clawd ? stand() : KDPose(_look.mascot); }
- (void)setLook:(KDLook *)l { if (!l || l == _look) return; BOOL same = [l.mascot isEqual:_look.mascot]; _look = l; if (same) [self setNeedsDisplay]; else { _entered = NO; [self resume]; } }   // a new mascot makes its entrance
- (void)dealloc { [_timer invalidate]; [_snowTimer invalidate]; [NSNotificationCenter.defaultCenter removeObserver:self]; }
- (CGFloat)cell { return round([UIFont systemFontOfSize:KDFontSize].pointSize * .7); }   // whole points keep the pixels sharp
- (CGSize)intrinsicContentSize { return CGSizeMake(UIViewNoIntrinsicMetric, [self cell] * 2 * 4); }  // three rows plus half a row above and below
- (void)setText:(NSString *)t {
    _text = [t copy]; NSArray<NSString *> *l = [t componentsSeparatedByString:@"\n"]; NSMutableAttributedString *s = [NSMutableAttributedString new]; NSString *first = l.firstObject ?: @""; NSRange v = [first rangeOfString:@" v" options:NSBackwardsSearch];
    if (v.location != NSNotFound) { [s appendAttributedString:KDStrB([first substringToIndex:v.location], KDText())]; [s appendAttributedString:KDStr([first substringFromIndex:v.location], KDDim())]; } else [s appendAttributedString:KDStrB(first, KDText())];
    for (NSUInteger i = 1; i < MIN(3, l.count); i++) [s appendAttributedString:KDStr([@"\n" stringByAppendingString:l[i]], KDDim())];
    CGFloat h = [self cell] * 2; NSMutableParagraphStyle *p = [NSMutableParagraphStyle new]; p.minimumLineHeight = p.maximumLineHeight = h; p.lineBreakMode = NSLineBreakByTruncatingMiddle; [s addAttribute:NSParagraphStyleAttributeName value:p range:NSMakeRange(0, s.length)];
    _label.attributedText = s; self.accessibilityLabel = t; [self invalidateIntrinsicContentSize]; [self setNeedsLayout]; [self setNeedsDisplay];
}
- (void)layoutSubviews { [super layoutSubviews]; CGFloat w = [self cell], x = w * 11; _label.frame = CGRectMake(x, w, MAX(0, self.bounds.size.width - x), w * 6); }
- (void)drawRect:(CGRect)r {
    CGFloat w = [self cell]; if (self.clawd) [KDClawdHeader drawPose:_pose at:CGPointMake(_dx * w, w) cell:w]; else [KDMascots drawPose:_pose at:CGPointMake(_dx * w, w + _dy * w / 2) pixel:w / 2 skin:KDHex(_look.skin)];
    CGRect text = CGRectMake(_label.frame.origin.x, w, [_label sizeThatFits:_label.bounds.size].width, w * 6);
    for (KDFlake *f in _flakes) {
        CGPoint p = CGPointMake(f.x * w, f.y * w * 2); if (CGRectIntersectsRect(text, CGRectMake(p.x, p.y, w, w * 2)) || p.x < w * 10) continue;   // never over the text or Clawd
        if (f.glyph) [f.glyph drawAtPoint:p withAttributes:@{NSFontAttributeName: KDMono(KDFontSize, NO), NSForegroundColorAttributeName: [f.glyph isEqual:@"✻"] ? KDHex(0xF2F5FA) : KDHex(0x8B919B)}]; else { [KDHex(f.drift ? 0xA3A9B3 : 0x5C6068) setFill]; UIRectFill(CGRectMake(p.x, p.y, 2, 2)); }
    }
}
#pragma mark Animation
- (void)play:(NSArray *)frames { _queue = frames; _at = 0; [_timer invalidate]; __weak typeof(self) w = self; _timer = [NSTimer timerWithTimeInterval:.065 repeats:YES block:^(NSTimer *t) { [w step]; }]; [NSRunLoop.mainRunLoop addTimer:_timer forMode:NSRunLoopCommonModes]; }
static NSArray *F(NSArray *pose, NSInteger dx, NSInteger ticks) { return @[pose, @(dx), @(ticks)]; }
- (void)step {
    NSUInteger t = _at++; for (NSArray *f in _queue) { NSUInteger n = [f[2] unsignedIntegerValue]; if (t < n) { NSInteger dy = f.count > 3 ? [f[3] integerValue] : 0; if (_pose != f[0] || _dx != [f[1] integerValue] || _dy != dy) { _pose = f[0]; _dx = [f[1] integerValue]; _dy = dy; [self setNeedsDisplay]; } return; } t -= n; }
    [_timer invalidate]; _timer = nil; _queue = nil; _pose = [self rest]; _dx = _dy = 0; [self setNeedsDisplay]; [self idle];
}
- (void)idle { if (!self.window || UIAccessibilityIsReduceMotionEnabled()) return; [_timer invalidate]; __weak typeof(self) w = self; _timer = [NSTimer timerWithTimeInterval:4 + arc4random_uniform(50) / 10. repeats:NO block:^(NSTimer *t) { [w fidget]; }]; [NSRunLoop.mainRunLoop addTimer:_timer forMode:NSRunLoopCommonModes]; }
- (void)fidget { [self play:self.clawd ? @[F(blink(), 0, 2)] : [KDMascots idleOf:_look.mascot]]; }
- (void)entrance {
    if (!self.clawd) { [self play:[KDMascots entranceOf:_look.mascot]]; return; }
    NSMutableArray *f = [NSMutableArray array];
    switch (arc4random_uniform(6)) {
        case 0: [f addObjectsFromArray:@[F(stand(), 0, 4), F(crouch(), 0, 1), F(dust(), 0, 1), F(armsUp(), 0, 4), F(crouch(), 0, 1), F(dust(), 0, 1), F(armsUp(), 0, 4), F(stand(), 0, 1)]]; break;
        case 1: [f addObjectsFromArray:@[F(stand(), 0, 4), F(crouch(), 0, 2), F(leap(), 0, 1), F(turnA(), 0, 1), F(side(), 0, 1), F(backTurn(), 0, 1), F(back(), 0, 1), F(backTurn(), 0, 1), F(side(), 0, 1), F(turnB(), 0, 1), F(leap(), 0, 1), F(crouch(), 0, 1), F(dust(), 0, 1)]]; break;
        case 2: [f addObjectsFromArray:@[F(P(@"         ", @"         ", @"         "), 0, 3), F(drop1(), 0, 1), F(drop2(), 0, 1), F(armsUp(), 0, 2), F(crouch(), 0, 1), F(dust(), 0, 2), F(stand(), 0, 1)]]; break;
        case 3: [f addObjectsFromArray:@[F(stand(), 0, 4), F(spin1(), 0, 1), F(spin2(), 0, 1), F(spin3(), 0, 1), F(spin4(), 0, 1), F(spin5(), 0, 1), F(spin6(), 0, 1), F(spin5(), 0, 1), F(spin7(), 0, 1), F(stand(), 0, 2), F(armsUp(), 0, 3)]]; break;
        case 4: [f addObjectsFromArray:@[F(stand(), 0, 4), F(lookL(), 0, 5), F(lookR(), 0, 5), F(lookL(), 0, 4), F(blink(), 0, 2)]]; break;
        default: for (NSInteger x = -9; x < 0; x++) [f addObject:F(x & 1 ? slideL() : slideR(), x, 2)]; [f addObjectsFromArray:@[F(walkL(), 0, 2), F(walkR(), 0, 2), F(armsUp(), 0, 4)]]; break;
    }
    [self play:f];
}
- (void)hop { if (_queue || UIAccessibilityIsReduceMotionEnabled()) return; if (!self.clawd) { [self play:[KDMascots tapOf:_look.mascot]]; return; }
    if (arc4random_uniform(3)) [self play:@[F(armsUpBlink(), 0, 3), F(dustBlink(), 0, 2), F(blink(), 0, 1), F(stand(), 0, 2), F(blink(), 0, 1)]];
    else [self play:@[F(walkL(), 0, 2), F(walkR(), 0, 2), F(walkL(), 0, 2), F(walkR(), 0, 2), F(walkL(), 0, 1), F(walkR(), 0, 1), F(armsUp(), 0, 3)]];
}
- (void)resume {
    [_timer invalidate]; _timer = nil; [_snowTimer invalidate]; _snowTimer = nil; _queue = nil; _pose = [self rest]; _dx = _dy = 0; _flakes = nil; [self setNeedsDisplay]; if (!self.window || UIAccessibilityIsReduceMotionEnabled()) return;
    if (!_entered) { _entered = YES; [self entrance]; } else [self idle];
    if (KDClawdHeader.snow) { _flakes = [NSMutableArray array]; __weak typeof(self) w = self; _snowTimer = [NSTimer timerWithTimeInterval:.16 repeats:YES block:^(NSTimer *t) { [w fall]; }]; [NSRunLoop.mainRunLoop addTimer:_snowTimer forMode:NSRunLoopCommonModes]; }
}
- (void)didMoveToWindow { [super didMoveToWindow]; if (!self.window || !_timer) [self resume]; }
- (void)fall {
    double cols = self.bounds.size.width / [self cell], rows = 4; if (cols < 1) return;
    for (KDFlake *f in _flakes) { f.y += f.speed; if (!arc4random_uniform(6)) f.x += f.drift; } [_flakes filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(KDFlake *f, id b) { return f.y < rows; }]];
    if (_flakes.count < cols / 7 && arc4random_uniform(3)) { KDFlake *f = [KDFlake new]; f.x = arc4random_uniform((uint32_t)(cols * 10)) / 10.; f.y = -.5; BOOL big = !arc4random_uniform(4); f.glyph = big ? (arc4random_uniform(3) ? @"*" : @"✻") : nil; f.speed = big ? .12 : .25; f.drift = (int)arc4random_uniform(3) - 1; [_flakes addObject:f]; } [self setNeedsDisplay];
}
@end
