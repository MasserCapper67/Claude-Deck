#import "KDChatVC.h"
#import "KDTheme.h"
#import "KDMarkdown.h"
#import "KDEffort.h"
#import "KDPerms.h"
#import "KDPrompt.h"
#import "KDStore.h"
#import "KDProcess.h"
#import "KDClawd.h"
#import "KDLook.h"
#import "KDRoot.h"
#import "KDUpdate.h"
#import "KDModels.h"
#import <PhotosUI/PhotosUI.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <UserNotifications/UserNotifications.h>
#define INFO_CACHE KD_HOME @"/.cache/claudedeck-info.json"

@interface KDInput : UITextView @property (copy) void (^onSend)(void), (^onEsc)(void), (^onMode)(void); @property (copy) void (^onImage)(UIImage *); @end
@implementation KDInput
- (NSArray *)keyCommands {
    UIKeyCommand *(^k)(NSString *, UIKeyModifierFlags, SEL, NSString *) = ^(NSString *i, UIKeyModifierFlags f, SEL s, NSString *t) { UIKeyCommand *c = [UIKeyCommand keyCommandWithInput:i modifierFlags:f action:s]; c.wantsPriorityOverSystemBehavior = YES; c.discoverabilityTitle = t; return c; };
    return @[k(@"\r", 0, @selector(kSend), @"Send"), k(UIKeyInputEscape, 0, @selector(kEsc), @"Interrupt"), k(@"\t", UIKeyModifierShift, @selector(kMode), @"Next permission mode")];
}
- (void)kSend { if (_onSend) _onSend(); } - (void)kEsc { if (_onEsc) _onEsc(); } - (void)kMode { if (_onMode) _onMode(); }
- (BOOL)canPerformAction:(SEL)a withSender:(id)s { return (a == @selector(paste:) && UIPasteboard.generalPasteboard.hasImages) || [super canPerformAction:a withSender:s]; }
- (void)paste:(id)s { UIImage *i = UIPasteboard.generalPasteboard.hasStrings ? nil : UIPasteboard.generalPasteboard.image; if (i && _onImage) _onImage(i); else [super paste:s]; }
@end

/// Message text. Selecting works per word or line; the actions for the whole message are in the same bubble.
@interface KDMessageView : UITextView @property (copy) void (^onCopyAll)(void), (^onMore)(void), (^onTap)(void), (^onCode)(NSString *act, NSString *code); @end
/// Kept apart from the text view: UITextView is the delegate of its own gestures, so these answers must not reach them.
@interface KDTapGuard : NSObject <UIGestureRecognizerDelegate> @property (weak) KDMessageView *view; @end
@interface KDMessageView () - (void)touchBegan:(CGPoint)p; - (NSArray *)codeAt:(CGPoint)p; @end
@implementation KDTapGuard
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)o { return YES; }
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)t { CGPoint p = [t locationInView:_view]; if (((UITapGestureRecognizer *)g).numberOfTapsRequired == 1) [_view touchBegan:p]; else if ([_view codeAt:p]) return NO; return YES; }   // a button needn't wait for a second tap
@end
@implementation KDMessageView { UITapGestureRecognizer *_one; KDTapGuard *_guard; NSRange _before; BOOL _onSelection; NSArray *_code; }
- (NSArray *)codeAt:(CGPoint)p {   // @[action, code or path] of the button there
    __block NSArray *hit = nil, *near = nil; NSTextStorage *s = self.textStorage; NSLayoutManager *m = self.layoutManager; UIEdgeInsets in = self.textContainerInset;
    [s enumerateAttribute:KDActKey inRange:NSMakeRange(0, s.length) options:0 usingBlock:^(id v, NSRange r, BOOL *stop) {
        if (!v) return; NSString *path = [s attribute:KDPathKey atIndex:r.location effectiveRange:NULL], *code = [s attribute:KDCodeKey atIndex:r.location effectiveRange:NULL]; CGFloat dx = code ? -8 : -3, dy = code ? -9 : -2;   // a link in a sentence has text close around it
        [m enumerateEnclosingRectsForGlyphRange:[m glyphRangeForCharacterRange:r actualCharacterRange:NULL] withinSelectedGlyphRange:NSMakeRange(NSNotFound, 0) inTextContainer:self.textContainer usingBlock:^(CGRect b, BOOL *end) { b = CGRectOffset(b, in.left, in.top); if (CGRectContainsPoint(b, p)) { hit = @[v, path ?: code ?: @""]; *end = YES; } else if (!near && CGRectContainsPoint(CGRectInset(b, dx, dy), p)) near = @[v, path ?: code ?: @""]; }]; if (hit) *stop = YES;
    }]; return hit ?: near;
}
- (void)copy:(id)s { if (self.selectedRange.length) KDPasteboard().string = KDPlain([self.textStorage attributedSubstringFromRange:self.selectedRange]); }
- (instancetype)initWithFrame:(CGRect)f textContainer:(NSTextContainer *)c {
    if ((self = [super initWithFrame:f textContainer:c])) { _guard = [KDTapGuard new]; _guard.view = self; UITapGestureRecognizer *two = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(kdNothing)]; two.numberOfTapsRequired = 2; two.cancelsTouchesInView = NO; two.delegate = _guard; _one = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(kdTapped)]; _one.cancelsTouchesInView = NO; _one.delegate = _guard; [_one requireGestureRecognizerToFail:two]; [self addGestureRecognizer:two]; [self addGestureRecognizer:_one];
        static dispatch_once_t once; dispatch_once(&once, ^{ UIMenuController.sharedMenuController.menuItems = @[[[UIMenuItem alloc] initWithTitle:@"Copy message" action:@selector(kdCopyAll:)], [[UIMenuItem alloc] initWithTitle:@"More…" action:@selector(kdMore:)]]; }); }
    return self;
}
- (BOOL)nearHandle:(CGPoint)p { UITextRange *r = self.selectedTextRange; if (!r || r.empty) return NO; for (UITextPosition *x in @[r.start, r.end]) if (CGRectContainsPoint(CGRectInset([self caretRectForPosition:x], -26, -22), p)) return YES; return NO; }
- (BOOL)inSelection:(CGPoint)p { for (UITextSelectionRect *x in [self selectionRectsForRange:self.selectedTextRange]) if (CGRectContainsPoint(x.rect, p)) return YES; return NO; }
- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)e { return [super pointInside:p withEvent:e] || [self nearHandle:p]; }   // the handles stick out of the text
- (void)touchBegan:(CGPoint)p { _before = self.selectedRange; _code = _before.length ? nil : [self codeAt:p]; _onSelection = _before.length && ([self nearHandle:p] || [self inSelection:p]); }
- (void)kdNothing {}
// A short drag of a selection handle also counts as a tap, so look at where the finger went down and what the selection was then.
- (void)kdTapped { if (_code && !self.selectedRange.length) { if (_onCode) _onCode(_code[0], _code[1]); } else if (!_before.length) { if (!self.selectedRange.length && _onTap) _onTap(); } else if (!_onSelection && NSEqualRanges(_before, self.selectedRange)) self.selectedRange = NSMakeRange(0, 0); }
- (void)kdCopyAll:(id)s { if (_onCopyAll) _onCopyAll(); self.selectedRange = NSMakeRange(0, 0); }
- (void)kdMore:(id)s { if (_onMore) _onMore(); }
- (BOOL)canPerformAction:(SEL)a withSender:(id)s { return a == @selector(kdCopyAll:) || a == @selector(kdMore:) || [super canPerformAction:a withSender:s]; }
@end

@interface KDCell : UITableViewCell @property KDMessageView *tv; @property (nonatomic) NSAttributedString *shown; @end
@implementation KDCell
- (void)setShown:(NSAttributedString *)s { if (_shown == s) return; NSRange r = _tv.selectedRange; BOOL same = _shown.length && [s.string hasPrefix:_shown.string]; _shown = s; _tv.attributedText = s; if (same && r.length && NSMaxRange(r) <= s.length) _tv.selectedRange = r; else if (_tv.selectedRange.length) _tv.selectedRange = NSMakeRange(0, 0); }
- (instancetype)initWithStyle:(UITableViewCellStyle)s reuseIdentifier:(NSString *)r {
    if ((self = [super initWithStyle:s reuseIdentifier:r])) {
        self.backgroundColor = UIColor.clearColor; self.selectionStyle = UITableViewCellSelectionStyleNone;
        _tv = [[KDMessageView alloc] initWithFrame:CGRectZero textContainer:nil]; _tv.scrollEnabled = NO; _tv.editable = NO; _tv.backgroundColor = UIColor.clearColor; _tv.textContainerInset = UIEdgeInsetsZero; _tv.textContainer.lineFragmentPadding = 0;
        _tv.linkTextAttributes = @{NSForegroundColorAttributeName: KDBlue(), NSUnderlineStyleAttributeName: @1}; _tv.tintColor = KDOrange(); _tv.translatesAutoresizingMaskIntoConstraints = NO; [self.contentView addSubview:_tv];
        NSLayoutConstraint *b = [_tv.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-7]; b.priority = 999;
        [NSLayoutConstraint activateConstraints:@[[_tv.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:7], b, [_tv.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:16], [_tv.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-16]]];
    }
    return self;
}
@end

@interface KDChatVC () <KDSessionDelegate, UITableViewDataSource, UITableViewDelegate, UITextViewDelegate, PHPickerViewControllerDelegate, UIDocumentPickerDelegate, UIPopoverPresentationControllerDelegate> @end
@implementation KDChatVC {
    UITableView *_table, *_palette; UIView *_box; KDInput *_input; UILabel *_status, *_foot; UIStackView *_bottom, *_chips, *_attach; UIButton *_send; UIView *_promptHost;
    UIButton *_bModel, *_bEffort, *_bMode, *_bCtx; NSLayoutConstraint *_inputH, *_paletteH, *_bottomC;
    NSMutableArray<KDPrompt *> *_prompts; NSMutableArray<NSDictionary *> *_images; NSArray<NSDictionary *> *_matches; NSString *_path, *_pendingShell, *_verb; BOOL _nameUnsent, _claiming, _ranHere, _apart; NSArray<NSNumber *> *_holders; NSTimer *_follow; NSDate *_loaded, *_reloaded; NSString *_lastSent;
    NSDate *_turnStart; NSTimer *_timer; long long _outTokens; double _ctx; double _five; BOOL _dirty, _scheduled, _starting; NSInteger _frame; UIBackgroundTaskIdentifier _bg; NSUInteger _shown; KDClawdHeader *_header; __weak KDEffortVC *_effortVC; NSString *_shownMode; NSArray<KDItem *> *_rows; NSArray *_drawn; NSString *_draft; UIButton *_notice;   // what the table shows now
}
- (instancetype)initWithCwd:(NSString *)cwd sessionId:(NSString *)sid path:(NSString *)path {
    if ((self = [super init])) {
        _session = [KDSession new]; _session.delegate = self; _session.cwd = cwd; _session.sessionId = sid; _session.resume = sid != nil; _path = path; _transcript = [KDTranscript new]; _transcript.folder = cwd; _lastUsed = NSDate.date;
        NSUserDefaults *d = NSUserDefaults.standardUserDefaults; _session.model = sid ? [KDModels defaultForSaved:path ?: [KDStore pathFor:sid]] : KDModels.defaultModel; _session.effort = [d stringForKey:@"effort"]; if ([_session.effort isEqual:@"max"]) _session.effort = nil; NSString *m = [d stringForKey:@"mode"]; if (!m) { m = [KDSettings read:[KDClaudeDir() stringByAppendingPathComponent:@"settings.json"] error:nil][@"permissions"]; m = [m isKindOfClass:NSDictionary.class] ? ((NSDictionary *)m)[@"defaultMode"] : nil; BOOL ok = NO; for (NSArray *x in KDModes()) if ([x[0] isEqual:m]) ok = YES; if (!ok) m = nil; } _session.mode = [m isEqual:@"bypassPermissions"] || !m ? @"default" : m;
        _prompts = [NSMutableArray array]; _images = [NSMutableArray array]; _ctx = -1; _bg = UIBackgroundTaskInvalid;
        NSData *c = [NSData dataWithContentsOfFile:INFO_CACHE]; if (c) _info = [NSJSONSerialization JSONObjectWithData:c options:0 error:nil];
        [self banner];
    }
    return self;
}
- (void)dealloc { [_timer invalidate]; [_session stop]; [NSNotificationCenter.defaultCenter removeObserver:self]; }
- (void)banner { [_transcript add:KDKindBanner text:[self headline]]; }
- (NSString *)headline {
    NSString *v = _info[@"claude_code_version"], *plan = [_info[@"account"] isKindOfClass:NSDictionary.class] && [_info[@"account"][@"subscriptionType"] isKindOfClass:NSString.class] ? _info[@"account"][@"subscriptionType"] : nil;
    return [NSString stringWithFormat:@"Claude Code%@\n%@%@%@\n%@", v.length ? [@" v" stringByAppendingString:v] : @"", [self modelName], _session.effort.length ? [NSString stringWithFormat:@" with %@ effort", _session.effort] : @"", plan ? [@" · " stringByAppendingString:plan] : @"", KDShortPath(_session.cwd)];
}
- (void)headerChanged { KDItem *b = _transcript.items.firstObject; if (b.kind != KDKindBanner) return; b.text = [self headline]; [b invalidate]; _header.text = b.text; _header.look = self.look; }
- (KDLook *)look { return [KDModels lookOf:_session.model]; }
- (BOOL)waiting { return _prompts.count > 0; }

#pragma mark Layout
- (void)viewDidLoad {
    [super viewDidLoad]; self.view.backgroundColor = KDBg(); __weak typeof(self) w = self;
    _table = [UITableView new]; KDStyleTable(_table); _table.separatorStyle = UITableViewCellSeparatorStyleNone; _table.dataSource = self; _table.delegate = self; _table.rowHeight = UITableViewAutomaticDimension; _table.estimatedRowHeight = 60; _table.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive; [_table registerClass:KDCell.class forCellReuseIdentifier:@"c"];
    _status = [UILabel new]; _status.font = KDMono(13, NO); _status.textColor = KDOrange(); _status.hidden = YES;
    _palette = [UITableView new]; KDStyleTable(_palette); _palette.backgroundColor = KDPanel(); _palette.dataSource = self; _palette.delegate = self; _palette.rowHeight = 44; _palette.hidden = YES; _palette.layer.borderWidth = 1; KDBorder(_palette, KDLine()); _palette.layer.cornerRadius = 6;
    _promptHost = [UIView new]; _promptHost.hidden = YES;
    _attach = [UIStackView new]; _attach.spacing = 6; _attach.hidden = YES;
    _box = [UIView new]; _box.layer.borderWidth = 1; _box.layer.cornerRadius = 6; KDBorder(_box, KDDim());
    UILabel *gt = [UILabel new]; gt.text = @">"; gt.font = KDMono(15, YES); gt.textColor = KDDim();
    _input = [KDInput new]; _input.backgroundColor = UIColor.clearColor; _input.textColor = KDText(); _input.tintColor = KDOrange(); _input.font = KDMono(15, NO); _input.delegate = self; _input.autocorrectionType = UITextAutocorrectionTypeNo; _input.autocapitalizationType = UITextAutocapitalizationTypeNone; _input.smartQuotesType = UITextSmartQuotesTypeNo; _input.smartDashesType = UITextSmartDashesTypeNo; _input.keyboardAppearance = UIKeyboardAppearanceDark; _input.accessibilityLabel = @"Message Claude";
    _input.onSend = ^{ [w submit]; }; _input.onEsc = ^{ [w interrupt]; }; _input.onMode = ^{ [w cycleMode]; }; _input.onImage = ^(UIImage *i) { [w addImage:i]; };
    UIButton *plus = KDButton(@"+", KDText(), nil); plus.accessibilityLabel = @"Attach"; plus.showsMenuAsPrimaryAction = YES; plus.menu = [self attachMenu];
    _send = KDButton(@"↵", KDOrange(), ^{ typeof(self) s = w; if (s.busy && !s->_input.text.length) [s interrupt]; else [s submit]; });
    for (UIView *v in @[gt, _input, plus, _send]) { v.translatesAutoresizingMaskIntoConstraints = NO; [_box addSubview:v]; }
    [plus setContentHuggingPriority:999 forAxis:0]; [_send setContentHuggingPriority:999 forAxis:0]; [_send setContentCompressionResistancePriority:1000 forAxis:0];
    _bModel = KDButton(@"model", KDText(), ^{ [w pickModel]; }); _bEffort = KDButton(@"effort", KDText(), ^{ [w pickEffort]; }); _bMode = KDButton(@"mode", KDText(), ^{ [w pickMode]; }); _bCtx = KDButton(@"ctx", KDDim(), ^{ [KDRoot.shared usage:0]; });
    _chips = [[UIStackView alloc] initWithArrangedSubviews:@[_bMode, _bModel, _bEffort, _bCtx, [UIView new]]]; _chips.spacing = 6;
    _bottom = [[UIStackView alloc] initWithArrangedSubviews:@[_status, _promptHost, _palette, _attach, _box, _chips, [self noticeRow]]]; _bottom.axis = UILayoutConstraintAxisVertical; _bottom.spacing = 8;
    for (UIView *v in @[_table, _bottom]) { v.translatesAutoresizingMaskIntoConstraints = NO; [self.view addSubview:v]; }
    _inputH = [_input.heightAnchor constraintEqualToConstant:38]; _paletteH = [_palette.heightAnchor constraintEqualToConstant:0]; _paletteH.priority = 990; UILayoutGuide *g = self.view.safeAreaLayoutGuide;
    _bottomC = [_bottom.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-8]; 
    [NSLayoutConstraint activateConstraints:@[
        [_table.topAnchor constraintEqualToAnchor:g.topAnchor], [_table.leadingAnchor constraintEqualToAnchor:g.leadingAnchor], [_table.trailingAnchor constraintEqualToAnchor:g.trailingAnchor], [_table.bottomAnchor constraintEqualToAnchor:_bottom.topAnchor constant:-6],
        [_bottom.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:14], [_bottom.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-14], _bottomC,
        [gt.leadingAnchor constraintEqualToAnchor:_box.leadingAnchor constant:12], [gt.topAnchor constraintEqualToAnchor:_box.topAnchor constant:13], [gt.widthAnchor constraintEqualToConstant:12],
        [_input.leadingAnchor constraintEqualToAnchor:gt.trailingAnchor constant:4], [_input.topAnchor constraintEqualToAnchor:_box.topAnchor constant:5], [_input.bottomAnchor constraintEqualToAnchor:_box.bottomAnchor constant:-5], _inputH,
        [plus.leadingAnchor constraintEqualToAnchor:_input.trailingAnchor constant:6], [plus.bottomAnchor constraintEqualToAnchor:_box.bottomAnchor constant:-6], [_send.leadingAnchor constraintEqualToAnchor:plus.trailingAnchor constant:6], [_send.trailingAnchor constraintEqualToAnchor:_box.trailingAnchor constant:-6], [_send.bottomAnchor constraintEqualToAnchor:plus.bottomAnchor],
        _paletteH, [_promptHost.heightAnchor constraintLessThanOrEqualToAnchor:self.view.heightAnchor multiplier:.58]]];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(kb:) name:UIKeyboardWillChangeFrameNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(bg) name:UIApplicationDidEnterBackgroundNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(notice) name:KDUpdateChanged object:nil]; [self notice]; if (_draft) { _input.text = _draft; _draft = nil; }
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"ellipsis.circle"] menu:nil]; self.navigationItem.rightBarButtonItem.accessibilityLabel = @"Chat actions";
    [self chrome]; [self reloadAll];
    if (_path) { NSString *p = _path; _path = nil; [_transcript add:KDKindNote text:@"Loading conversation…"]; [self load:p then:^{ typeof(self) s = w; [s bottom:NO]; if ([s hold] == KDHoldWorking) [s follow]; }]; }
    else { if (_welcome) { [self greet]; [self reloadAll]; } if (!_session.resume) [self ensureStarted]; }
}
- (void)greet { if (_welcome) [_transcript add:KDKindNote text:_welcome]; _welcome = nil; }
- (void)load:(NSString *)p then:(void (^)(void))then {
    __weak typeof(self) w = self; NSDate *d = [NSFileManager.defaultManager attributesOfItemAtPath:p error:nil].fileModificationDate; NSString *folder = _session.cwd;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ KDTranscript *t = [KDStore loadPath:p]; t.folder = folder; for (KDItem *i in t.items) [i render];
        dispatch_async(dispatch_get_main_queue(), ^{ typeof(self) s = w; if (!s) return; BOOL at = [s atBottom]; s->_loaded = d; s->_transcript = t; KDItem *b = [KDItem new]; b.kind = KDKindBanner; b.text = [s headline]; [t.items insertObject:b atIndex:0]; if (s->_background) { if (t.items.lastObject.kind == KDKindTurn) [t.items removeLastObject]; [s backgroundNote]; } /* that turn is not done yet */ [s greet]; [s reloadAll]; if (at) [s bottom:NO]; if (then) then(); }); });
}
- (void)kb:(NSNotification *)n {
    CGRect f = [self.view convertRect:[n.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue] fromView:nil]; CGFloat o = MAX(0, CGRectGetMaxY(self.view.bounds) - self.view.safeAreaInsets.bottom - f.origin.y);
    if (f.size.height < 1) o = 0; BOOL at = [self atBottom]; _bottomC.constant = -8 - o;
    [UIView animateWithDuration:[n.userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue] animations:^{ [self.view layoutIfNeeded]; }]; if (at) [self bottom:NO];
}
- (void)viewDidLayoutSubviews { [super viewDidLayoutSubviews]; [self fitInput]; BOOL small = self.view.bounds.size.width < 560; _bEffort.hidden = small; }
- (void)fitInput { CGFloat h = MIN(170, MAX(38, [_input sizeThatFits:CGSizeMake(_input.bounds.size.width, 9999)].height)); if (fabs(h - _inputH.constant) > .5) _inputH.constant = h; }
- (NSString *)modelName { if ([KDModels isOther:_session.model]) return [KDModels titleOf:_session.model]; NSString *m = _session.model.length ? _session.model : @"default"; for (NSDictionary *x in _info[@"models"]) if ([x[@"value"] isEqual:m]) return x[@"displayName"] ?: m; return m; }
- (void)chrome {
    if (![_shownMode isEqual:_session.mode]) { _shownMode = _session.mode; [NSNotificationCenter.defaultCenter postNotificationName:@"KDMode" object:self]; }
    if (!self.isViewLoaded) return; NSDictionary *names = @{@"default": @"› ask first", @"acceptEdits": @"» accept edits", @"plan": @"‖ plan mode", @"auto": @"» auto mode", @"dontAsk": @"› don't ask", @"bypassPermissions": @"⚠︎ bypass"}; NSString *m = _session.mode;
    void (^set)(UIButton *, NSString *, UIColor *) = ^(UIButton *b, NSString *t, UIColor *c) { UIButtonConfiguration *x = b.configuration; if ([x.title isEqual:t] && x.baseForegroundColor == c) return; x.title = t; x.baseForegroundColor = c; b.configuration = x; };
    set(_bMode, names[m] ?: m, [m isEqual:@"plan"] ? KDHex(0x5FB8AC) : [m isEqual:@"acceptEdits"] ? KDBlue() : [m isEqual:@"bypassPermissions"] ? KDRed() : [m isEqual:@"auto"] ? KDYellow() : KDDim());
    set(_bModel, [self modelName], KDText()); NSString *lv = _session.effort.length ? _session.effort : @"default"; NSMutableAttributedString *et = [KDEffortText(@"effort: ", nil, KDMono(13, NO), -1) mutableCopy]; [et appendAttributedString:KDEffortText(lv, lv, KDMono(13, NO), -1)]; if (_session.ultracode) [et appendAttributedString:KDEffortText(@" + ultracode", @"ultracode", KDMono(13, NO), -1)];
    if (![_bEffort.configuration.attributedTitle isEqual:et]) { UIButtonConfiguration *x = _bEffort.configuration; x.titleTextAttributesTransformer = nil; x.attributedTitle = et; _bEffort.configuration = x; }
    set(_bCtx, _ctx >= 0 ? [NSString stringWithFormat:@"context %.0f%%%@", _ctx, _five > 0 ? [NSString stringWithFormat:@" · 5h %.0f%%", _five * 100] : @""] : @"usage", _ctx > 80 ? KDYellow() : KDDim());
    set(_send, _busy && !_input.text.length ? @"■" : @"↵", _busy && !_input.text.length ? KDRed() : KDOrange()); _send.accessibilityLabel = _busy && !_input.text.length ? @"Stop" : @"Send";
    KDBorder(_box, [m isEqual:@"plan"] ? KDHex(0x48968C) : [_input.text hasPrefix:@"!"] ? KDHex(0xFD5DB1) : KDDim());
    [self headerChanged]; if (KDRoot.shared.chat == self && KDLook.current != self.look) [KDRoot.shared dress]; self.title = _chatTitle ?: KDShortPath(_session.cwd); self.navigationItem.rightBarButtonItem.menu = [self chatMenu];
}
- (void)refresh { _header.text = _header.text; [self chrome]; for (KDItem *i in _transcript.items) [i invalidate]; [self reloadAll]; }
#pragma mark Updates
- (UIView *)noticeRow { __weak typeof(self) w = self; _notice = KDButton(@"", KDGreen(), ^{ [w noticeTapped]; }); UIButtonConfiguration *x = UIButtonConfiguration.plainButtonConfiguration; x.contentInsets = NSDirectionalEdgeInsetsMake(2, 4, 2, 4); x.titleLineBreakMode = NSLineBreakByTruncatingTail; _notice.configuration = x; _notice.contentHorizontalAlignment = UIControlContentHorizontalAlignmentTrailing; _notice.hidden = YES; return _notice; }
- (void)notice {
    [KDUpdate installed:_info[@"claude_code_version"]]; if (!_notice) return; NSString *v = KDUpdate.ready, *cc = KDUpdate.claudeCode, *bad = KDUpdate.failed, *t = nil; UIColor *c = KDGreen();
    if (v) t = [NSString stringWithFormat:@"✓ Update installed (%@) · /restart to update", v]; else if (cc) { t = [NSString stringWithFormat:@"Update available: Claude Code %@ · tap to ask Claude", cc]; c = KDYellow(); } else if (bad) { t = [NSString stringWithFormat:@"✗ Claude Deck %@ couldn't start · using %@", bad, KDUpdate.version]; c = KDRed(); }
    BOOL at = !self.isViewLoaded || [self atBottom]; _notice.hidden = !t; if (!t) return; UIButtonConfiguration *x = _notice.configuration; x.attributedTitle = [[NSAttributedString alloc] initWithString:t attributes:@{NSFontAttributeName: KDMono(12, NO), NSForegroundColorAttributeName: c}]; _notice.configuration = x; if (at && self.view.window) { [self.view layoutIfNeeded]; [self bottom:NO]; }
}
- (void)noticeTapped {
    if (KDUpdate.ready) { [KDRoot.shared restart]; return; } NSString *cc = KDUpdate.claudeCode, *bad = KDUpdate.failed;   // written, not sent: the user decides
    if (cc) [[KDRoot.shared newChat:KD_HOME] insert:[NSString stringWithFormat:@"Claude Code %@ is out; this iPad has %@. Download it, patch it for iOS like the installed one (see CLAUDE.md), test it beside the installed one, and keep the old version so I can go back. Ask me before you switch.", cc, _info[@"claude_code_version"]]];
    else if (bad) [[KDRoot.shared newChat:[KD_HOME stringByAppendingPathComponent:@"ClaudeDeck"]] insert:[NSString stringWithFormat:@"Claude Deck %@ couldn't start, so the app went back to %@. Find out why (docs/DEVELOPMENT.md, Updates).", bad, KDUpdate.version]];
}
- (NSDictionary *)state {
    NSString *t = self.isViewLoaded ? _input.text : _draft; if (self.queued.length) t = t.length ? [NSString stringWithFormat:@"%@\n%@", self.queued, t] : self.queued; BOOL chat = _session.resume && _session.sessionId && !_session.fork; if (!chat && !t.length) return nil;
    NSMutableDictionary *d = [@{@"cwd": _session.cwd, @"mode": _session.mode ?: @"default"} mutableCopy]; if (chat) d[@"id"] = _session.sessionId; if (t.length) d[@"draft"] = t; if (_session.model.length) d[@"model"] = _session.model; if (_session.effort.length) d[@"effort"] = _session.effort; return d;
}
- (void)takeState:(NSDictionary *)s { NSString *(^str)(NSString *) = ^NSString *(NSString *k) { return [s[k] isKindOfClass:NSString.class] ? s[k] : nil; }; _draft = str(@"draft"); _session.mode = [str(@"mode") isEqual:@"bypassPermissions"] ? @"default" : str(@"mode") ?: @"default"; _session.model = str(@"model"); _session.effort = str(@"effort"); }
#pragma mark Transcript updates
- (BOOL)atBottom { return _table.contentOffset.y + _table.bounds.size.height >= _table.contentSize.height - 80; }
- (void)bottom:(BOOL)a { NSInteger n = [_table numberOfRowsInSection:0]; if (n) [_table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:n - 1 inSection:0] atScrollPosition:UITableViewScrollPositionBottom animated:a]; }
- (BOOL)selecting { for (UITableViewCell *c in _table.visibleCells) if ([c isKindOfClass:KDCell.class] && ((KDCell *)c).tv.selectedRange.length) return YES; return NO; }
/// Updates only the rows that changed. Reloading everything would drop the user's text selection ten times a second.
- (void)sync {
    NSArray<KDItem *> *now = _transcript.items.copy; NSUInteger n = _rows.count; BOOL grown = now.count >= n; for (NSUInteger i = 0; grown && i < n; i++) if (now[i] != _rows[i]) grown = NO;
    if (!grown || !n || (NSUInteger)[_table numberOfRowsInSection:0] != n) { [self reloadAll]; return; }
    NSMutableArray *fresh = [NSMutableArray array], *stale = [NSMutableArray array], *drawn = [NSMutableArray array];
    for (NSUInteger i = 0; i < now.count; i++) { id d = now[i].kind == KDKindBanner ? NSNull.null : [now[i] render]; [drawn addObject:d]; NSIndexPath *p = [NSIndexPath indexPathForRow:i inSection:0]; if (i >= n) [fresh addObject:p]; else if (d != _drawn[i]) [stale addObject:p]; }
    _rows = now; _drawn = drawn; if (!fresh.count && !stale.count) return;
    [UIView performWithoutAnimation:^{ if (fresh.count) [self->_table insertRowsAtIndexPaths:fresh withRowAnimation:UITableViewRowAnimationNone]; if (stale.count) [self->_table reconfigureRowsAtIndexPaths:stale]; [self->_table layoutIfNeeded]; }];
}
- (void)reloadAll { NSArray<KDItem *> *now = _transcript.items.copy; NSMutableArray *d = [NSMutableArray array]; for (KDItem *i in now) [d addObject:i.kind == KDKindBanner ? NSNull.null : [i render]]; _rows = now; _drawn = d; [UIView performWithoutAnimation:^{ [self->_table reloadData]; [self->_table layoutIfNeeded]; }]; }
- (void)changed {   // coalesced to ~10 updates per second
    if (_scheduled || !self.isViewLoaded) return; _scheduled = YES; __weak typeof(self) w = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 100 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ typeof(self) s = w; if (!s) return; s->_scheduled = NO; if (!s.view.window) { s->_dirty = YES; return; } BOOL at = [s atBottom] && ![s selecting]; [s sync]; if (at) [s bottom:NO]; });
}
- (void)viewDidAppear:(BOOL)a { [super viewDidAppear:a]; if (_dirty) { _dirty = NO; [self reloadAll]; [self bottom:NO]; } }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return t == _palette ? _matches.count : _rows.count; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    if (t == _palette) {
        UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"p"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"p"]; NSDictionary *m = _matches[p.row];
        c.backgroundColor = KDPanel(); c.textLabel.font = KDMono(14, NO); c.textLabel.textColor = KDBlue(); c.textLabel.text = m[@"show"]; c.detailTextLabel.font = KDMono(11, NO); c.detailTextLabel.textColor = KDDim(); c.detailTextLabel.text = m[@"desc"]; return c;
    }
    KDItem *i = _rows[p.row];
    if (i.kind == KDKindBanner) {   // one header view per chat, so reloading the table doesn't restart the animation
        UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"b"]; if (!c) { c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"b"]; c.backgroundColor = UIColor.clearColor; c.selectionStyle = UITableViewCellSelectionStyleNone; }
        if (!_header) { _header = [KDClawdHeader new]; _header.look = self.look; _header.translatesAutoresizingMaskIntoConstraints = NO; } if (![_header.text isEqual:i.text]) _header.text = i.text;
        if (_header.superview != c.contentView) { [c.contentView addSubview:_header]; [NSLayoutConstraint activateConstraints:@[[_header.topAnchor constraintEqualToAnchor:c.contentView.topAnchor constant:4], [_header.bottomAnchor constraintEqualToAnchor:c.contentView.bottomAnchor constant:-4], [_header.leadingAnchor constraintEqualToAnchor:c.contentView.leadingAnchor constant:16], [_header.trailingAnchor constraintEqualToAnchor:c.contentView.trailingAnchor constant:-16]]]; }
        return c;
    }
    KDCell *c = [t dequeueReusableCellWithIdentifier:@"c" forIndexPath:p]; c.shown = [i render]; if (c.tv.selectable == i.streaming) c.tv.selectable = !i.streaming; __weak typeof(self) w = self; __weak KDItem *wi = i;
    c.tv.onCopyAll = ^{ UIPasteboard.generalPasteboard.string = wi.result ?: wi.text ?: @""; }; c.tv.onMore = ^{ [w more:wi]; }; c.tv.onTap = ^{ [w tapped:wi]; }; c.tv.onCode = ^(NSString *act, NSString *code) { [w code:code act:act]; }; c.contentView.backgroundColor = i.kind == KDKindUser ? KDSel() : UIColor.clearColor; return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p { if (t == _palette) [self pickMatch:_matches[p.row]]; else [self tapped:_rows[p.row]]; }
- (void)tapped:(KDItem *)i { if ([self selecting]) { for (UITableViewCell *c in _table.visibleCells) if ([c isKindOfClass:KDCell.class]) ((KDCell *)c).tv.selectedRange = NSMakeRange(0, 0); return; } if (i.expandable) { i.expanded = !i.expanded; [i invalidate]; [self sync]; if (i.expanded && i == _rows.lastObject) { [_table layoutIfNeeded]; if (i.kind == KDKindTurn) [self bottom:YES]; } } else [_input resignFirstResponder]; }
- (void)code:(NSString *)code act:(NSString *)act { if ([act isEqual:@"term"]) [KDRoot.shared typeInTerminal:code cwd:_session.cwd]; else if ([act isEqual:@"file"]) [KDRoot.shared showFile:code]; else { KDPasteboard().string = code; KDToast(self.view, @"Copied"); } }
- (void)more:(KDItem *)i {
    if (!i) return; NSString *cmd = [i.input[@"command"] isKindOfClass:NSString.class] ? i.input[@"command"] : nil, *file = [i.input[@"file_path"] isKindOfClass:NSString.class] ? i.input[@"file_path"] : nil; NSMutableArray *o = [NSMutableArray arrayWithObject:@[@"copy", i.result ? @"Copy output" : @"Copy message"]]; __weak typeof(self) w = self;
    if (cmd) [o addObject:@[@"cmd", @"Copy command"]]; if (file) { [o addObject:@[@"path", @"Copy file path"]]; [o addObject:@[@"file", @"Mention file"]]; } if (i.kind == KDKindUser) { [o addObject:@[@"edit", @"Edit as new message"]]; if (i.uuid) [o addObject:@[@"rewind", @"Rewind files to before this"]]; }
    NSUInteger n = [_rows indexOfObjectIdenticalTo:i]; UIView *from = n == NSNotFound ? nil : [_table cellForRowAtIndexPath:[NSIndexPath indexPathForRow:n inSection:0]];
    [self sheet:@"This message" options:o current:nil from:from ?: _box done:^(NSString *v) { UIPasteboard *b = UIPasteboard.generalPasteboard; if ([v isEqual:@"copy"]) b.string = i.result ?: i.text ?: @""; else if ([v isEqual:@"cmd"]) b.string = cmd; else if ([v isEqual:@"path"]) b.string = file; else if ([v isEqual:@"file"]) [w attachPath:file]; else if ([v isEqual:@"edit"]) [w insert:i.text]; else [w rewind:i.uuid]; }];
}
#pragma mark Session
// The app can be closed without warning, by an update or by iOS. Claude then carries on alone. When the chat is opened again that process
// is waited for or ended, never worked around: starting beside it would make a copy of the chat.
- (KDHold)hold {
    _holders = nil; if (_session.running || !_session.resume || _session.fork) return KDHoldNone; NSMutableSet *mine = [NSMutableSet set]; for (KDChatVC *c in KDRoot.shared.chats) if (c.session.running && c.session.sessionId) [mine addObject:c.session.sessionId];
    NSArray *p = nil; KDHold h = [KDStore holdOn:_session.sessionId excluding:mine pids:&p]; _holders = p; _session.why = h == KDHoldWorking ? @"Claude is still working on this chat in the background" : h == KDHoldElsewhere ? @"This chat is open in a terminal" : nil; return h;
}
- (void)backgroundNote { [_transcript add:KDKindNote text:_queued ? @"Claude is still working on this in the background. Your message will be sent when that is done." : @"Claude is still working on this in the background, since before the app was closed. This page updates by itself."]; }
- (void)follow {
    if (_follow) return; _background = YES; _reloaded = NSDate.date; [self backgroundNote]; [self changed]; [KDRoot.shared chatChanged]; __weak typeof(self) w = self;
    _follow = [NSTimer scheduledTimerWithTimeInterval:2 repeats:YES block:^(NSTimer *t) { typeof(self) s = w; if (!s) { [t invalidate]; return; } [s followed]; }];
}
- (void)unfollow { [_follow invalidate]; _follow = nil; _background = NO; }
- (void)followed {
    NSString *p = [KDStore pathFor:_session.sessionId]; __weak typeof(self) w = self;
    if ([self hold] == KDHoldWorking) {
        NSDate *d = p ? [NSFileManager.defaultManager attributesOfItemAtPath:p error:nil].fileModificationDate : nil; if (!d || [d isEqual:_loaded] || -_reloaded.timeIntervalSinceNow < 8 || [self selecting]) return; _reloaded = NSDate.date; [self load:p then:nil]; return;
    }
    [self unfollow]; [KDRoot.shared chatChanged]; void (^go)(void) = ^{ typeof(self) s = w; if (!s) return; [s notify:@"Claude is done" body:s->_transcript.lastText ?: @""]; if (s->_queued) { [s ensureStarted]; [s flush]; } }; if (p && !_ranHere) [self load:p then:go]; else go();
}
- (void)claim {   // ends the old process, shows what it still wrote, then goes on in the same chat
    if (_claiming) return; _claiming = YES; [self unfollow]; __weak typeof(self) w = self;
    [KDStore end:_holders done:^(BOOL ok) {
        typeof(self) s = w; if (!s) return; void (^go)(void) = ^{ typeof(self) s = w; if (!s) return; s->_claiming = NO; [s ensureStarted]; [s flush]; };
        if (!ok) { s->_claiming = NO; [s unqueue]; KDAlert(s.view.window ? s : KDRoot.shared, @"Couldn't take over this chat", @"Its old Claude process doesn't stop. Try again in a moment."); return; }
        NSString *p = s->_ranHere ? nil : [KDStore pathFor:s.session.sessionId]; if (p) [s load:p then:go]; else go();
    }];
}
- (void)flush { NSString *t = _queued; if (!t || !_session.running) return; _queued = nil; [self send:t]; }
- (void)unqueue { NSString *t = _queued; _queued = nil; if (t.length && !_input.text.length) { _input.text = t; [self textViewDidChange:_input]; } }
- (void)sendLater:(NSString *)t {   // the chat can't start yet
    if (_queued.length && t.length) t = [_queued stringByAppendingFormat:@"\n\n%@", t]; KDHold h = _claiming ? KDHoldLeftover : [self hold]; if (_claiming) { _queued = t; return; } if (h != KDHoldWorking && h != KDHoldElsewhere) return;
    __weak typeof(self) w = self; BOOL work = h == KDHoldWorking; _queued = t;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:work ? @"Claude is still working on this chat" : @"This chat is open in a terminal" message:work ? @"The app was closed while Claude was working, so it carried on in the background." : @"Close it there and send your message again, or go on in a copy." preferredStyle:UIAlertControllerStyleAlert];
    void (^add)(NSString *, UIAlertActionStyle, void (^)(KDChatVC *)) = ^(NSString *n, UIAlertActionStyle st, void (^b)(KDChatVC *)) { [a addAction:[UIAlertAction actionWithTitle:n style:st handler:^(UIAlertAction *x) { KDChatVC *s = w; if (s) b(s); }]]; };
    if (work) { add(@"Send when it's done", UIAlertActionStyleDefault, ^(KDChatVC *s) { [s wait]; }); add(@"Stop it and send now", UIAlertActionStyleDestructive, ^(KDChatVC *s) { [s takeOver]; }); }
    else add(@"Go on in a copy", UIAlertActionStyleDefault, ^(KDChatVC *s) { [s branch]; [s flush]; });
    add(@"Cancel", UIAlertActionStyleCancel, ^(KDChatVC *s) { [s unqueue]; }); [self.view.window ? self : KDRoot.shared presentViewController:a animated:YES completion:nil];
}
- (void)wait { if (_follow) { [self backgroundNote]; [self changed]; } else [self follow]; }
- (void)takeOver { if ([self hold] == KDHoldNone) { [self unfollow]; [self ensureStarted]; [self flush]; } else [self claim]; }
- (void)branch { [_session stop]; [self unfollow]; _session.fork = YES; _apart = YES; [_transcript add:KDKindNote text:@"✻ Branched. New messages go to a copy; the original stays as it is."]; [self changed]; [self ensureStarted]; }
- (void)ensureStarted {
    if (_session.running || _starting || _claiming) return; KDHold h = [self hold]; if (h == KDHoldLeftover) { [self claim]; return; } if (h == KDHoldWorking) { [self follow]; return; } if (h == KDHoldElsewhere) return; _starting = YES; _ranHere = YES; [self unfollow];
    if (_name && (!_session.resume || _session.fork)) _nameUnsent = YES;   // a new process doesn't know it yet
    [KDRoot.shared makeRoomFor:self]; [_session start]; _starting = NO; [KDRoot.shared chatChanged];
}
- (void)stopProcess { [_session stop]; [self clearPrompts]; [self setBusy:NO]; }
- (void)titleChanged { [self chrome]; [KDRoot.shared chatChanged]; }
- (void)askNameFrom:(UIViewController *)vc {
    __weak typeof(self) w = self; [self.view endEditing:YES];
    KDAskName(vc, _chatTitle, _session.resume && !_busy ? ^{ [w send:@"/rename"]; } : nil, ^(NSString *n) { [w nameChat:n]; });
}
- (void)nameChat:(NSString *)n {
    n = [KDStore cleanName:n]; if (!n.length) return; _name = n; _chatTitle = n; _nameUnsent = YES; [self titleChanged]; [self saveName];
}
- (void)saveName {   // through Claude if it runs, else into the saved file; a chat without either gets its name when it starts
    if (!_nameUnsent) return; NSString *n = _name; __weak typeof(self) w = self;
    void (^done)(NSString *) = ^(NSString *e) {
        typeof(self) s = w; if (!s || ![s->_name isEqual:n]) return; s->_nameUnsent = NO;
        if (e) { s->_name = nil; KDAlert(s.view.window ? s : KDRoot.shared, @"Couldn't rename", e); } [KDRoot.shared chatChanged];
    };
    if (_session.running) [_session control:@{@"subtype": @"rename_session", @"title": n, @"source": @"host"} done:^(NSDictionary *r, NSString *e) { typeof(self) s = w; if (e && s && !s.session.running) { if ([s->_name isEqual:n]) [s saveName]; } else done(e); }];
    else if (_session.resume && !_session.fork && [KDStore pathFor:_session.sessionId]) [KDStore rename:_session.sessionId to:n done:done];
}
- (void)sessionReady:(KDSession *)s {
    [self saveName];
    [self checkUltracode];
    _info = s.info; [self notice]; [self headerChanged]; if ([KDModels isOther:s.model]) {   // its list of models has Claude's names on other models: keep the real one
        NSData *c = [NSData dataWithContentsOfFile:INFO_CACHE]; NSDictionary *was = c ? [NSJSONSerialization JSONObjectWithData:c options:0 error:nil] : nil; NSMutableDictionary *i = [s.info mutableCopy]; i[@"models"] = [was isKindOfClass:NSDictionary.class] && [was[@"models"] isKindOfClass:NSArray.class] ? was[@"models"] : @[]; [i removeObjectForKey:@"account"]; _info = i; [self headerChanged]; [self chrome]; return;
    }
    NSData *d = [NSJSONSerialization dataWithJSONObject:@{@"commands": s.info[@"commands"] ?: @[], @"models": s.info[@"models"] ?: @[], @"agents": s.info[@"agents"] ?: @[], @"claude_code_version": s.info[@"claude_code_version"] ?: @""} options:0 error:nil];
    [NSFileManager.defaultManager createDirectoryAtPath:INFO_CACHE.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil]; [d writeToFile:INFO_CACHE atomically:YES];
    [self headerChanged];
    [self chrome];
}
- (void)session:(KDSession *)s message:(NSDictionary *)m {
    NSString *t = m[@"type"], *st = m[@"subtype"];
    if ([t isEqual:@"system"]) {
        if ([m[@"permissionMode"] isKindOfClass:NSString.class] && ![m[@"permissionMode"] isEqual:s.mode]) { s.mode = m[@"permissionMode"]; [self chrome]; }
        if ([st isEqual:@"init"]) { if (_apart) { _apart = NO; [KDStore keepApart:s.sessionId]; } [KDRoot.shared chatChanged]; if (!_busy) [self setBusy:YES]; }
        if ([st isEqual:@"session_title_changed"] && [m[@"title"] isKindOfClass:NSString.class] && [m[@"title"] length] && !_nameUnsent && ![m[@"title"] isEqual:_name]) { _name = _chatTitle = [m[@"title"] copy]; [self titleChanged]; }
        if ([st isEqual:@"commands_changed"] && m[@"commands"] && _info) { NSMutableDictionary *i = [_info mutableCopy]; i[@"commands"] = m[@"commands"]; _info = i; }
        if ([st isEqual:@"status"] && [m[@"status"] isEqual:@"compacting"]) _verb = @"Compacting";
    }
    if ([t isEqual:@"rate_limit_event"]) { id u = m[@"rate_limit_info"][@"unifiedWindows"][@"five_hour"][@"utilization"]; if ([u isKindOfClass:NSNumber.class]) _five = [u doubleValue]; [self chrome]; }
    if ([_transcript ingest:m]) [self changed];
    if ([t isEqual:@"result"]) { [self setBusy:NO]; [self finished:m]; }
}
- (void)finished:(NSDictionary *)m {
    __weak typeof(self) w = self;
    [_session control:@{@"subtype": @"get_context_usage"} done:^(NSDictionary *r, NSString *e) { typeof(self) s = w; if ([r[@"percentage"] isKindOfClass:NSNumber.class]) { s->_ctx = [r[@"percentage"] doubleValue]; [s chrome]; } }];
    [self notify:@"Claude is done" body:_transcript.lastText ?: @""]; if (_bg != UIBackgroundTaskInvalid) { [UIApplication.sharedApplication endBackgroundTask:_bg]; _bg = UIBackgroundTaskInvalid; }
}
- (void)notify:(NSString *)t body:(NSString *)b {
    if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) return; UNMutableNotificationContent *c = [UNMutableNotificationContent new]; c.title = t; c.body = b.length > 160 ? [b substringToIndex:[b rangeOfComposedCharacterSequenceAtIndex:160].location] : b; c.sound = UNNotificationSound.defaultSound;
    [UNUserNotificationCenter.currentNotificationCenter addNotificationRequest:[UNNotificationRequest requestWithIdentifier:NSUUID.UUID.UUIDString content:c trigger:nil] withCompletionHandler:nil];
}
- (void)bg { if (!_busy || _bg != UIBackgroundTaskInvalid) return; __weak typeof(self) w = self; _bg = [UIApplication.sharedApplication beginBackgroundTaskWithExpirationHandler:^{ typeof(self) s = w; if (!s) return; [UIApplication.sharedApplication endBackgroundTask:s->_bg]; s->_bg = UIBackgroundTaskInvalid; }]; }
- (void)session:(KDSession *)s exited:(int)c error:(NSString *)e {
    [self clearPrompts]; BOOL was = _busy; [self setBusy:NO]; [_transcript finishStreaming]; e = [e stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (c || was) { [_transcript add:KDKindError text:[NSString stringWithFormat:@"Claude stopped (code %d%@).%@ Send a message to start it again.", c, c == 137 ? @", killed – usually low memory" : @"", e.length ? [@"\n" stringByAppendingString:e] : @""]]; }
    [self changed]; [KDRoot.shared chatChanged];
}
- (void)setBusy:(BOOL)b {
    if (b == _busy) { [self chrome]; return; } _busy = b; [_timer invalidate]; _timer = nil; _status.hidden = !b;
    if (b) {
        NSArray *v = @[@"Pondering", @"Clauding", @"Noodling", @"Brewing", @"Percolating", @"Tinkering", @"Conjuring", @"Simmering", @"Wrangling", @"Puzzling", @"Cogitating", @"Moseying"]; _verb = v[arc4random_uniform((uint32_t)v.count)]; _turnStart = NSDate.date; _outTokens = 0; [_transcript beginTurn]; __weak typeof(self) w = self;
        _timer = [NSTimer scheduledTimerWithTimeInterval:.15 repeats:YES block:^(NSTimer *t) { [w tick]; }]; [self tick];
    }
    [self chrome]; [KDRoot.shared chatChanged];
}
- (void)tick {
    long long d = _transcript.turnTokens - _outTokens; _outTokens += d > 3 ? d / 3 : MAX(0, d);   // counts up instead of jumping, and waits when the exact number is below the estimate
    NSArray *f = @[@"·", @"✢", @"✱", @"✶", @"✻", @"✽", @"✻", @"✶", @"✱", @"✢"]; _status.text = [NSString stringWithFormat:@"%@ %@… (%@%@ · %@)", f[_frame++ % f.count], _prompts.count ? @"Waiting for you" : _verb, KDDuration(-_turnStart.timeIntervalSinceNow), _outTokens ? [NSString stringWithFormat:@" · ↓ %@ tokens", KDTokens(_outTokens)] : @"", @"esc or ■ to interrupt"]; }
- (void)interrupt { if (!_busy) return; [_session control:@{@"subtype": @"interrupt"} done:nil]; [self clearPrompts]; }
#pragma mark Prompts
- (void)session:(KDSession *)s request:(NSDictionary *)r id:(NSString *)rid {
    if (![r[@"subtype"] isEqual:@"can_use_tool"]) { [s answer:rid response:nil]; return; } __weak typeof(self) w = self;
    KDPrompt *p = [[KDPrompt alloc] initWithRequest:r id:rid host:self done:^(NSDictionary *resp, NSString *mode) { typeof(self) x = w; [x.session answer:rid response:resp]; if (mode) [x setMode:mode]; [x removePrompt:rid]; }];
    [_prompts addObject:p]; [self showPrompt]; [self notify:@"Claude needs your permission" body:[r[@"description"] isKindOfClass:NSString.class] ? r[@"description"] : r[@"tool_name"]]; [KDRoot.shared chatChanged];
}
- (void)session:(KDSession *)s cancelledRequest:(NSString *)rid { [self removePrompt:rid]; }
- (void)removePrompt:(NSString *)rid { [_prompts filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(KDPrompt *p, id b) { return ![p.requestId isEqual:rid]; }]]; [self showPrompt]; [KDRoot.shared chatChanged]; }
- (void)clearPrompts { [_prompts removeAllObjects]; [self showPrompt]; }
- (void)showPrompt {
    if (!self.isViewLoaded) return; KDPrompt *p = _prompts.firstObject; BOOL at = [self atBottom]; if (_promptHost.subviews.firstObject == p && p) return; for (UIView *v in _promptHost.subviews) [v removeFromSuperview]; _promptHost.hidden = !p;
    if (p) { [_input resignFirstResponder]; p.translatesAutoresizingMaskIntoConstraints = NO; [_promptHost addSubview:p]; [NSLayoutConstraint activateConstraints:@[[p.topAnchor constraintEqualToAnchor:_promptHost.topAnchor], [p.bottomAnchor constraintEqualToAnchor:_promptHost.bottomAnchor], [p.leadingAnchor constraintEqualToAnchor:_promptHost.leadingAnchor], [p.trailingAnchor constraintEqualToAnchor:_promptHost.trailingAnchor]]]; }
    [self.view layoutIfNeeded]; if (at) [self bottom:NO];
}
#pragma mark Sending
- (void)insert:(NSString *)t { (void)self.view; _input.text = _input.text.length ? [NSString stringWithFormat:@"%@ %@", _input.text, t] : t; [self textViewDidChange:_input]; [_input becomeFirstResponder]; }
- (void)attachPath:(NSString *)p { [self insert:[NSString stringWithFormat:[p containsString:@" "] ? @"@\"%@\" " : @"@%@ ", p]]; }
- (void)submit {
    NSString *t = [_input.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; if (!t.length && !_images.count) return;
    _input.text = @""; [self textViewDidChange:_input]; [self send:t];
}
- (void)send:(NSString *)t {
    _lastUsed = NSDate.date;
    if ([t hasPrefix:@"!"] && t.length > 1) { [self shell:[[t substringFromIndex:1] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet]]; return; }
    if ([t hasPrefix:@"/"] && [self slash:t]) return;
    [self ensureStarted]; if (!_session.running) { [self sendLater:t]; return; }
    NSMutableArray *blocks = [NSMutableArray array]; for (NSDictionary *i in _images) [blocks addObject:i[@"block"]]; NSString *full = _pendingShell ? [_pendingShell stringByAppendingFormat:@"\n%@", t] : t; _pendingShell = nil;
    if (full.length) [blocks addObject:@{@"type": @"text", @"text": full}]; NSUInteger n = _images.count; [_images removeAllObjects]; [self drawAttachments];
    NSString *show = t; for (NSUInteger i = 0; i < n; i++) show = [show stringByAppendingString:show.length ? @"\n[Image]" : @"[Image]"];
    KDItem *u = [_transcript add:KDKindUser text:show]; u.uuid = [_session sendContent:blocks.count == 1 && full.length ? full : blocks];
    if (!_chatTitle && t.length && ![t hasPrefix:@"/"]) _chatTitle = t.length > 60 ? [t substringToIndex:[t rangeOfComposedCharacterSequenceAtIndex:60].location] : t;
    [self setBusy:YES]; [self changed]; __weak typeof(self) w = self; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 150 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ [w bottom:YES]; });
}
- (BOOL)slash:(NSString *)t {   // commands with a native screen, or that only exist in the terminal interface
    NSString *c = [[t componentsSeparatedByString:@" "].firstObject substringFromIndex:1].lowercaseString, *arg = t.length > c.length + 2 ? [t substringFromIndex:c.length + 2] : @""; KDRoot *r = KDRoot.shared;
    if ([@[@"clear", @"new", @"reset"] containsObject:c]) { [r newChat:_session.cwd]; return YES; }
    if ([c isEqual:@"rename"] && (arg.length || !_session.resume)) {   // without a name, Claude makes one up from the conversation
        if (arg.length) { [self nameChat:arg]; [_transcript add:KDKindNote text:[@"Chat renamed to: " stringByAppendingString:_name ?: @""]]; [self changed]; } else [self askNameFrom:self.view.window ? self : r]; return YES; }
    if ([c isEqual:@"model"]) { if (arg.length) [self setModel:[KDModels valueForTyped:arg] ?: arg]; else [self pickModel]; return YES; }
    if ([c isEqual:@"effort"]) {
        NSString *l = arg.lowercaseString; if (!l.length) [self pickEffort]; else if ([l isEqual:@"ultracode"]) [self setEffort:_session.effort ultracode:YES]; else if ([[self effortLevels] containsObject:l]) [self setEffort:l];
        else [self failed:[NSString stringWithFormat:@"Unknown effort level. Use %@ or ultracode.", [[self effortLevels] componentsJoinedByString:@", "]]]; return YES; }
    if ([c isEqual:@"resume"] || [c isEqual:@"continue"]) { [r showColumn:UISplitViewControllerColumnPrimary]; return YES; }
    if ([c isEqual:@"plan"]) { [self setMode:@"plan"]; if (arg.length) [self send:arg]; return YES; }
    if ([c isEqual:@"snow"]) { KDClawdHeader.snow = !KDClawdHeader.snow; [_transcript add:KDKindNote text:KDClawdHeader.snow ? @"Snow on" : @"Snow off"]; [self changed]; return YES; }
    if ([c isEqual:@"restart"]) { [r restart]; return YES; }
    if ([c isEqual:@"diff"]) { [r show:@"changes"]; return YES; }
    if ([c isEqual:@"exit"] || [c isEqual:@"quit"]) { [r closeChat:self]; return YES; }
    if ([@[@"usage", @"cost"] containsObject:c]) { [r usage:0]; return YES; } if ([c isEqual:@"context"]) { [r usage:1]; return YES; } if ([c isEqual:@"stats"]) { [r usage:2]; return YES; }
    if ([c isEqual:@"permissions"] || [c isEqual:@"allowed-tools"]) { [r permissions:0]; return YES; } if ([c isEqual:@"add-dir"]) { [r permissions:6]; return YES; }
    if ([c isEqual:@"help"]) { [r show:@"control"]; return YES; }
    if ([@[@"login", @"logout", @"config", @"settings", @"theme", @"hooks", @"plugin", @"plugins", @"rewind", @"checkpoint", @"statusline", @"memory", @"vim", @"keybindings", @"tasks", @"bashes", @"export", @"mcp", @"agents", @"doctor", @"status", @"sandbox", @"privacy-settings", @"install-github-app", @"release-notes", @"output-style", @"color", @"terminal-setup", @"ide", @"chrome", @"remote-control", @"feedback", @"bug", @"skills", @"artifacts"] containsObject:c]) { [self openInTerminal:t]; return YES; }
    return NO;
}
- (void)openInTerminal:(NSString *)cmd {
    if (_busy) { KDAlert(self, @"Claude is still working", @"Wait for it to finish or stop it first. This opens the same conversation in the terminal."); return; }
    NSString *sid = _session.resume ? _session.sessionId : nil; [_session stop]; [KDRoot.shared chatChanged]; BOOL has = sid && _transcript.items.count > 1;
    if (has) [_transcript add:KDKindNote text:@"Opened in the terminal. Close it there before continuing here."];
    [self changed]; NSString *c = @"claude", *pre = nil; if ([KDModels isOther:_session.model]) { pre = [KDModels terminalPrefixOf:_session.model]; if (!pre) { [self failed:@"This model isn't set up any more."]; return; } c = [c stringByAppendingFormat:@" --model %@", KDQuote([KDModels modelOf:_session.model])]; }
    if (has) c = [c stringByAppendingFormat:@" --resume %@", KDQuote(sid)]; if (cmd.length) c = [c stringByAppendingFormat:@" %@", KDQuote(cmd)]; if (pre) c = [NSString stringWithFormat:@"(%@exec %@)", pre, c]; [KDRoot.shared terminal:c cwd:_session.cwd];   // in brackets, so what runs in that terminal later is not affected
}
- (void)shell:(NSString *)cmd {
    KDItem *u = [_transcript add:KDKindUser text:[@"! " stringByAppendingString:cmd]]; (void)u; KDItem *o = [_transcript add:KDKindNote text:@"Running…"]; [self changed]; __weak typeof(self) w = self;
    void (^show)(NSString *) = ^(NSString *s) { NSString *x = s.length > 20000 ? [s substringFromIndex:[s rangeOfComposedCharacterSequenceAtIndex:s.length - 20000].location] : s; o.text = [NSString stringWithFormat:@"\n```\n%@\n```", [x stringByTrimmingCharactersInSet:NSCharacterSet.newlineCharacterSet]]; [o invalidate]; [w changed]; };
    KDRun(cmd, _session.cwd, show, ^(int st, NSString *s) { typeof(self) x = w; if (!x) return; show(s.length ? s : [NSString stringWithFormat:@"(no output, exit %d)", st]); NSString *cut = s.length > 30000 ? [s substringToIndex:[s rangeOfComposedCharacterSequenceAtIndex:30000].location] : s; x->_pendingShell = [x->_pendingShell ?: @"" stringByAppendingFormat:@"<bash-input>%@</bash-input>\n<bash-stdout>%@</bash-stdout>\n(exit code %d; the user ran this themselves)\n", cmd, cut, st]; });
}
- (void)rewind:(NSString *)u {
    [self ensureStarted]; __weak typeof(self) w = self;
    [_session control:@{@"subtype": @"rewind_files", @"user_message_id": u, @"dry_run": @YES} done:^(NSDictionary *r, NSString *e) {
        if (e || ![r[@"canRewind"] boolValue]) { KDAlert(w, @"Can't rewind", e ?: r[@"error"] ?: @"No checkpoint for this message."); return; } NSArray *f = [r[@"filesChanged"] isKindOfClass:NSArray.class] ? r[@"filesChanged"] : @[];
        KDConfirm(w, @"Rewind files?", [NSString stringWithFormat:@"Restores files Claude edited to how they were before this message. The conversation stays. Changes made by shell commands are not undone.\n\n%@", f.count ? [f componentsJoinedByString:@"\n"] : @"No changed files reported."], @"Rewind", ^{
            [w.session control:@{@"subtype": @"rewind_files", @"user_message_id": u} done:^(NSDictionary *r2, NSString *e2) { typeof(self) s = w; NSString *er = e2 ?: ([r2[@"canRewind"] boolValue] ? nil : [r2[@"error"] description] ?: @"unknown error"); [s->_transcript add:er ? KDKindError : KDKindNote text:er ? [@"Rewind failed: " stringByAppendingString:er] : @"✻ Files rewound"]; [s changed]; }]; }); }];
}
#pragma mark Settings
- (void)failed:(NSString *)e { [_transcript add:KDKindError text:e]; [self changed]; }
- (void)setModel:(NSString *)m {
    KDProvider *to = [KDModels providerOf:m], *from = [KDModels providerOf:_session.model]; if ([KDModels isOther:m] && !to) { [self failed:@"This model isn't set up any more."]; return; }
    if (to != from || [KDModels isOther:m] != [KDModels isOther:_session.model]) { [self moveTo:m]; return; }
    NSString *old = _session.model; _session.model = [m isEqual:@"default"] ? nil : m; [self chrome]; if (!_session.running) { [KDModels setDefaultModel:_session.model]; return; } __weak typeof(self) w = self;
    [_session control:@{@"subtype": @"set_model", @"model": [KDModels modelOf:m]} done:^(NSDictionary *r, NSString *e) { typeof(self) s = w; if (e) { s.session.model = old; [s failed:[@"Could not switch model: " stringByAppendingString:e]]; } else { [KDModels setDefaultModel:s.session.model]; [s->_transcript add:KDKindNote text:[@"Set model to " stringByAppendingString:[s modelName]]]; [s changed]; [s checkUltracode]; } [s chrome]; }];
}
/// To another company's model or back. The process keeps its address and key for life, so it has to be a new one.
- (void)moveTo:(NSString *)m {
    UIViewController *on = self.view.window ? self : KDRoot.shared; if (_busy) { KDAlert(on, @"Claude is still working", @"Wait for it to finish or stop it first. Then you can switch."); return; } __weak typeof(self) w = self; KDProvider *p = [KDModels providerOf:m];
    void (^go)(void) = ^{ typeof(self) s = w; if (!s) return; [s.session stop]; s.session.model = [m isEqual:@"default"] ? nil : m; s.session.ultracode = NO; [KDModels setDefaultModel:s.session.model]; [s->_transcript add:KDKindNote text:[@"Set model to " stringByAppendingString:[s modelName]]]; s->_ctx = -1; s->_five = 0; [s changed]; [s effortChanged]; [s ensureStarted]; };
    BOOL said = NO; for (KDItem *i in _transcript.items) if (i.kind == KDKindUser) said = YES;
    if (p && said) KDConfirm(on, [NSString stringWithFormat:@"Continue this chat with %@?", p.name], [NSString stringWithFormat:@"The whole conversation so far goes to %@, including files and command output in it. To keep it from them, start a new chat instead.", p.name], @"Continue", go); else go();
}
- (void)addModel:(KDProvider *)p preset:(BOOL)b { __weak typeof(self) w = self; [self.view endEditing:YES]; [self.view.window ? self : KDRoot.shared presentViewController:[[KDModelForm alloc] initWith:p preset:b done:^(KDProvider *n) { [w setModel:[NSString stringWithFormat:@"other/%@/%@", n.pid, n.models[0]]]; }] animated:YES completion:nil]; }
- (void)setEffort:(NSString *)l { [self setEffort:l ultracode:_session.ultracode]; }
- (void)setEffort:(NSString *)l ultracode:(BOOL)u {
    NSString *old = _session.effort; BOOL oldU = _session.ultracode; _session.effort = l; _session.ultracode = u; [self effortChanged];
    if (l.length && ![l isEqual:@"max"]) [NSUserDefaults.standardUserDefaults setObject:l forKey:@"effort"];   // like Claude Code, max is for this session only
    if (!_session.running) return; __weak typeof(self) w = self;
    [_session control:@{@"subtype": @"apply_flag_settings", @"settings": _session.effortSettings} done:^(NSDictionary *r, NSString *e) {
        typeof(self) s = w; if (!s) return; if (e) { s.session.effort = old; s.session.ultracode = oldU; [s failed:[@"Could not change effort: " stringByAppendingString:e]]; [s effortChanged]; } else [s checkUltracode]; }];
}
- (void)effortChanged { [self chrome]; if (_effortVC.level != _session.effort && _session.effort.length) _effortVC.level = _session.effort; if (_effortVC && _effortVC.ultracode != _session.ultracode) _effortVC.ultracode = _session.ultracode; [NSNotificationCenter.defaultCenter postNotificationName:@"KDEffort" object:self]; }
- (void)checkUltracode {   // an organisation or the model can refuse it without an error
    if (!_session.ultracode || !_session.running) return; __weak typeof(self) w = self;
    [_session control:@{@"subtype": @"get_settings"} done:^(NSDictionary *r, NSString *e) {
        typeof(self) s = w; if (!s || !r || !s.session.ultracode || [r[@"applied"][@"ultracode"] boolValue]) return; s.session.ultracode = NO; [s failed:@"Ultracode isn't available for this model or account."]; [s effortChanged]; }];
}
- (void)setMode:(NSString *)m {
    __weak typeof(self) w = self; NSString *old = _session.mode;
    if ([m isEqual:@"bypassPermissions"] && !_session.allowBypass) {
        UIViewController *on = self.view.window ? self : KDRoot.shared; KDConfirm(on, @"Bypass all permission checks?", @"Claude will run any command and change any file on this iPad without asking. A mistake could damage your data or the jailbreak. This applies to this chat only.", @"Bypass", ^{ typeof(self) s = w; if (s.busy) { KDAlert(s.view.window ? s : KDRoot.shared, @"Claude is still working", @"Try again when it has finished."); return; } [s.session stop]; s.session.allowBypass = YES; s.session.mode = m; [s ensureStarted]; [s chrome]; }); return;
    }
    _session.mode = m; [self chrome]; if (![m isEqual:@"bypassPermissions"] && ![m isEqual:@"plan"]) [NSUserDefaults.standardUserDefaults setObject:m forKey:@"mode"]; if (!_session.running) return;
    [_session control:@{@"subtype": @"set_permission_mode", @"mode": m} done:^(NSDictionary *r, NSString *e) { if (e) { w.session.mode = old; [w failed:[@"Could not change mode: " stringByAppendingString:e]]; [w chrome]; if (w && !w.view.window) KDAlert(KDRoot.shared, @"Could not change mode", e); } }];
}
- (void)cycleMode { NSArray *m = @[@"default", @"acceptEdits", @"plan", @"auto"]; NSUInteger i = [m indexOfObject:_session.mode ?: @""]; [self setMode:m[i == NSNotFound ? 0 : (i + 1) % m.count]]; }
- (void)sheet:(NSString *)t options:(NSArray<NSArray *> *)o current:(NSString *)c from:(UIView *)v done:(void (^)(NSString *))d {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:t message:nil preferredStyle:v.window ? UIAlertControllerStyleActionSheet : UIAlertControllerStyleAlert];
    for (NSArray *x in o) [a addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"%@%@", [x[0] isEqual:c] ? @"✔︎ " : @"", x[1]] style:[x[0] isEqual:@"bypassPermissions"] ? UIAlertActionStyleDestructive : UIAlertActionStyleDefault handler:^(UIAlertAction *z) { d(x[0]); }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]]; a.popoverPresentationController.sourceView = v; a.popoverPresentationController.sourceRect = v.bounds; [self.view.window ? self : KDRoot.shared presentViewController:a animated:YES completion:nil];
}
- (void)pickModel { NSMutableArray *o = [NSMutableArray array]; for (NSDictionary *m in _info[@"models"]) [o addObject:@[m[@"value"], m[@"displayName"] ?: m[@"value"]]]; if (!o.count) [o addObjectsFromArray:@[@[@"default", @"Default"], @[@"opus", @"Opus"], @[@"sonnet", @"Sonnet"], @[@"haiku", @"Haiku"]]];
    [o addObjectsFromArray:KDModels.choices]; BOOL deep = [[KDModels.providers valueForKey:@"pid"] containsObject:@"deepseek"]; if (!deep) [o addObject:@[@"+deepseek", @"+ Add DeepSeek…"]]; [o addObject:@[@"+other", @"+ Add another model…"]]; __weak typeof(self) w = self;
    [self sheet:@"Model" options:o current:_session.model ?: @"default" from:_bModel done:^(NSString *v) { if ([v isEqual:@"+deepseek"]) [w addModel:KDModels.deepSeek preset:YES]; else if ([v isEqual:@"+other"]) [w addModel:[KDProvider new] preset:NO]; else [w setModel:v]; }]; }
- (NSArray<NSString *> *)effortLevels { for (NSDictionary *m in _info[@"models"]) if ([m[@"value"] isEqual:_session.model.length ? _session.model : @"default"]) { NSArray *l = m[@"supportedEffortLevels"]; return [l isKindOfClass:NSArray.class] && l.count ? l : @[]; } return @[@"low", @"medium", @"high", @"xhigh", @"max"]; }
- (KDEffortVC *)effortScreen {
    __weak typeof(self) w = self; KDEffortVC *v = [[KDEffortVC alloc] initWithLevels:[self effortLevels] level:_session.effort ultracode:_session.ultracode]; _effortVC = v;
    v.onLevel = ^(NSString *l) { [w setEffort:l]; }; v.onUltracode = ^(BOOL on) { typeof(self) s = w; [s setEffort:s.session.effort ultracode:on]; };
    if (!_session.effort.length && _session.running) { __weak KDEffortVC *x = v; [_session control:@{@"subtype": @"get_settings"} done:^(NSDictionary *r, NSString *e) { id l = r[@"applied"][@"effort"]; if (!x.level && [l isKindOfClass:NSString.class]) x.level = l; }]; }
    return v;
}
- (void)pickEffort {
    if (![self effortLevels].count) { KDAlert(self.view.window ? self : KDRoot.shared, @"No effort setting", [[self modelName] stringByAppendingString:@" always works at the same effort."]); return; }
    [self.view endEditing:YES]; [self ensureStarted]; KDEffortVC *v = [self effortScreen]; UIView *from = _bEffort.hidden ? _bModel : _bEffort;
    if (from.window) { v.modalPresentationStyle = UIModalPresentationPopover; UIPopoverPresentationController *p = v.popoverPresentationController; p.sourceView = from; p.sourceRect = from.bounds; p.delegate = self; p.backgroundColor = KDPanel(); p.permittedArrowDirections = UIPopoverArrowDirectionDown | UIPopoverArrowDirectionUp; [self presentViewController:v animated:YES completion:nil]; }
    else { v.modalPresentationStyle = UIModalPresentationFormSheet; [KDRoot.shared presentViewController:v animated:YES completion:nil]; }
}
- (UIModalPresentationStyle)adaptivePresentationStyleForPresentationController:(UIPresentationController *)c traitCollection:(UITraitCollection *)t { return UIModalPresentationNone; }
- (void)pickMode { __weak typeof(self) w = self; [self sheet:@"Permission mode" options:@[@[@"default", @"Ask before edits and commands"], @[@"acceptEdits", @"Accept file edits automatically"], @[@"plan", @"Plan only, change nothing"], @[@"auto", @"Auto: Claude checks risky actions itself"], @[@"dontAsk", @"Don't ask: refuse what isn't allowed"], @[@"bypassPermissions", @"Bypass all checks (dangerous)"], @[@"rules", @"Rules and defaults…"]] current:_session.mode from:_bMode done:^(NSString *v) { if ([v isEqual:@"rules"]) [KDRoot.shared permissions:0]; else [w setMode:v]; }]; }
- (UIMenu *)chatMenu {
    __weak typeof(self) w = self; UIAction *(^a)(NSString *, NSString *, void (^)(void)) = ^(NSString *t, NSString *i, void (^b)(void)) { return [UIAction actionWithTitle:t image:[UIImage systemImageNamed:i] identifier:nil handler:^(UIAction *x) { b(); }]; };
    return [UIMenu menuWithTitle:@"" children:@[
        a(@"New chat here", @"plus", ^{ [KDRoot.shared newChat:w.session.cwd]; }),
        a(@"Rename…", @"pencil", ^{ [w askNameFrom:w]; }),
        a(@"Branch into a copy", @"arrow.triangle.branch", ^{ KDChatVC *s = w; if (!s.session.resume || s.busy) { KDAlert(s, @"Nothing to branch yet", @"Send a message first and let Claude finish."); return; } [s branch]; }),
        a(@"Compact conversation", @"arrow.down.right.and.arrow.up.left", ^{ [w send:@"/compact"]; }),
        a(@"Copy conversation", @"doc.on.doc", ^{ NSMutableArray *x = [NSMutableArray array]; for (KDItem *i in w.transcript.items) if (i.kind != KDKindBanner && i.kind != KDKindTurn) [x addObject:KDPlain([i render])]; UIPasteboard.generalPasteboard.string = [x componentsJoinedByString:@"\n\n"]; }),
        a(@"Open in terminal", @"terminal", ^{ [w openInTerminal:nil]; }),
        a(@"Text size +", @"textformat.size.larger", ^{ KDFontSize = MIN(22, KDFontSize + 1); [NSUserDefaults.standardUserDefaults setDouble:KDFontSize forKey:@"font"]; [w refresh]; }),
        a(@"Text size −", @"textformat.size.smaller", ^{ KDFontSize = MAX(10, KDFontSize - 1); [NSUserDefaults.standardUserDefaults setDouble:KDFontSize forKey:@"font"]; [w refresh]; }),
        a(@"Close chat", @"xmark", ^{ [KDRoot.shared closeChat:w]; })]];
}
#pragma mark Palette
- (void)textViewDidBeginEditing:(UITextView *)t { [self ensureStarted]; }
- (void)textViewDidChange:(UITextView *)t { [self fitInput]; [self chrome]; [self match]; }
- (void)match {
    NSString *t = _input.text; NSMutableArray *m = [NSMutableArray array];
    if ([t hasPrefix:@"/"] && ![t containsString:@" "] && ![t containsString:@"\n"]) {
        NSString *q = [t substringFromIndex:1].lowercaseString; NSMutableArray *sub = [NSMutableArray array]; NSMutableSet *seen = [NSMutableSet set]; NSMutableArray *all = [_info[@"commands"] mutableCopy] ?: [NSMutableArray array];
        for (NSString *n in @[@"resume", @"plan", @"diff", @"snow", @"rewind", @"permissions", @"hooks", @"plugin", @"memory", @"login", @"logout", @"help", @"export", @"status", @"restart"]) [all addObject:@{@"name": n, @"description": [n isEqual:@"restart"] ? (KDUpdate.ready ? [NSString stringWithFormat:@"Restart to update to %@", KDUpdate.ready] : @"Restart Claude Deck and come back to these chats") : [@[@"resume", @"plan", @"diff", @"snow", @"help", @"permissions"] containsObject:n] ? @"Built into this app" : @"Opens in the terminal"}];
        for (NSDictionary *c in all) { NSString *n = c[@"name"]; if (![n isKindOfClass:NSString.class] || [n hasPrefix:@"__"] || [seen containsObject:n]) continue; [seen addObject:n]; NSRange r = q.length ? [n.lowercaseString rangeOfString:q] : NSMakeRange(0, 0); if (r.location == NSNotFound) continue; [r.location ? sub : m addObject:@{@"show": [NSString stringWithFormat:@"/%@ %@", n, c[@"argumentHint"] ?: @""], @"desc": c[@"description"] ?: @"", @"put": [NSString stringWithFormat:@"/%@ ", n]}]; }
        [m addObjectsFromArray:sub];
    } else {
        NSString *w = [t componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].lastObject;
        if ([w hasPrefix:@"@"]) {
            NSString *q = [w substringFromIndex:1], *dir = [q hasSuffix:@"/"] ? q : q.stringByDeletingLastPathComponent, *leaf = [q hasSuffix:@"/"] ? @"" : q.lastPathComponent, *abs = [dir hasPrefix:@"/"] ? dir : [dir hasPrefix:@"~"] ? [KD_HOME stringByAppendingPathComponent:[dir substringFromIndex:1]] : [_session.cwd stringByAppendingPathComponent:dir];
            for (NSString *f in [[NSFileManager.defaultManager contentsOfDirectoryAtPath:abs error:nil] sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)]) { if (leaf.length ? ![f.lowercaseString hasPrefix:leaf.lowercaseString] : [f hasPrefix:@"."]) continue; BOOL d = NO; [NSFileManager.defaultManager fileExistsAtPath:[abs stringByAppendingPathComponent:f] isDirectory:&d]; NSString *full = [([dir hasPrefix:@"~"] ? abs : dir) stringByAppendingPathComponent:f]; [m addObject:@{@"show": d ? [f stringByAppendingString:@"/"] : f, @"desc": d ? @"folder" : @"file", @"put": [NSString stringWithFormat:@"%@@%@%@", [t substringToIndex:t.length - w.length], full, d ? @"/" : @" "]}]; if (m.count > 60) break; }
        }
    }
    _matches = m; _palette.hidden = !m.count; _paletteH.constant = MIN(m.count, 5) * 44; [_palette reloadData]; if (m.count) [_palette scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:0] atScrollPosition:UITableViewScrollPositionTop animated:NO];
}
- (void)pickMatch:(NSDictionary *)m { _input.text = m[@"put"]; [self textViewDidChange:_input]; }
#pragma mark Attachments
- (UIMenu *)attachMenu {
    __weak typeof(self) w = self;
    return [UIMenu menuWithTitle:@"" children:@[
        [UIAction actionWithTitle:@"Photo" image:[UIImage systemImageNamed:@"photo"] identifier:nil handler:^(UIAction *a) { PHPickerConfiguration *c = [PHPickerConfiguration new]; c.selectionLimit = 5; c.filter = PHPickerFilter.imagesFilter; PHPickerViewController *p = [[PHPickerViewController alloc] initWithConfiguration:c]; p.delegate = w; [w presentViewController:p animated:YES completion:nil]; }],
        [UIAction actionWithTitle:@"Document" image:[UIImage systemImageNamed:@"doc"] identifier:nil handler:^(UIAction *a) { UIDocumentPickerViewController *p = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeItem] asCopy:YES]; p.delegate = w; p.allowsMultipleSelection = YES; [w presentViewController:p animated:YES completion:nil]; }],
        [UIAction actionWithTitle:@"File on this iPad" image:[UIImage systemImageNamed:@"folder"] identifier:nil handler:^(UIAction *a) { [KDRoot.shared show:@"files"]; }],
        [UIAction actionWithTitle:@"Paste image" image:[UIImage systemImageNamed:@"doc.on.clipboard"] identifier:nil handler:^(UIAction *a) { UIImage *i = UIPasteboard.generalPasteboard.image; if (i) [w addImage:i]; else KDAlert(w, @"No image on the clipboard", nil); }]]];
}
- (void)addImage:(UIImage *)i {
    CGFloat m = MAX(i.size.width, i.size.height) * i.scale, k = MIN(1, 1568 / MAX(m, 1)); CGSize z = CGSizeMake(MAX(1, i.size.width * i.scale * k), MAX(1, i.size.height * i.scale * k)); UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat new]; f.scale = 1; f.opaque = YES;
    UIImage *s = [[[UIGraphicsImageRenderer alloc] initWithSize:z format:f] imageWithActions:^(UIGraphicsImageRendererContext *c) { [UIColor.whiteColor setFill]; [c fillRect:(CGRect){CGPointZero, z}]; [i drawInRect:(CGRect){CGPointZero, z}]; }]; NSData *d = UIImageJPEGRepresentation(s, .85);
    [_images addObject:@{@"image": s, @"block": @{@"type": @"image", @"source": @{@"type": @"base64", @"media_type": @"image/jpeg", @"data": [d base64EncodedStringWithOptions:0]}}}]; [self drawAttachments];
}
- (void)drawAttachments {
    for (UIView *v in _attach.arrangedSubviews) [v removeFromSuperview]; _attach.hidden = !_images.count; __weak typeof(self) w = self;
    [_images enumerateObjectsUsingBlock:^(NSDictionary *d, NSUInteger i, BOOL *s) { [self->_attach addArrangedSubview:KDButton([NSString stringWithFormat:@"[Image %lu] ✕", (unsigned long)i + 1], KDBlue(), ^{ typeof(self) x = w; [x->_images removeObject:d]; [x drawAttachments]; })]; }]; [_attach addArrangedSubview:[UIView new]];
}
- (void)picker:(PHPickerViewController *)p didFinishPicking:(NSArray<PHPickerResult *> *)r { [p dismissViewControllerAnimated:YES completion:nil]; __weak typeof(self) w = self; for (PHPickerResult *x in r) [x.itemProvider loadObjectOfClass:UIImage.class completionHandler:^(id o, NSError *e) { dispatch_async(dispatch_get_main_queue(), ^{ if (o) [w addImage:o]; else [w failed:[@"Could not load the photo: " stringByAppendingString:e.localizedDescription ?: @""]]; }); }]; }
- (void)documentPicker:(UIDocumentPickerViewController *)c didPickDocumentsAtURLs:(NSArray<NSURL *> *)u {
    NSString *dir = [KD_HOME stringByAppendingPathComponent:@"ClaudeDeck Uploads"]; NSFileManager *fm = NSFileManager.defaultManager; [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    for (NSURL *x in u) { NSString *n = x.lastPathComponent, *to = [dir stringByAppendingPathComponent:n]; for (int i = 2; [fm fileExistsAtPath:to]; i++) to = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"%@-%d%@", n.stringByDeletingPathExtension, i, n.pathExtension.length ? [@"." stringByAppendingString:n.pathExtension] : @""]]; NSError *e; if ([fm copyItemAtPath:x.path toPath:to error:&e]) [self attachPath:to]; else [self failed:e.localizedDescription]; }
}
@end
