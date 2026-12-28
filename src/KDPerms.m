#import "KDPerms.h"
#import "KDTheme.h"
#import "KDRoot.h"
#import "KDChatVC.h"
#import "KDPanels.h"
#import "KDProcess.h"
#import <JavaScriptCore/JavaScriptCore.h>
#define GREY KDHex(0xA8A8A8)
#define DICT(x) ([(x) isKindOfClass:NSDictionary.class] ? (NSDictionary *)(x) : nil)
#define LIST(x) ([(x) isKindOfClass:NSArray.class] ? (NSArray *)(x) : @[])
#define STRING(x) ([(x) isKindOfClass:NSString.class] ? (NSString *)(x) : nil)
NSArray<NSArray *> *KDModes(void) {
    return @[@[@"default", @"Ask first", @"Asks before edits and commands."], @[@"acceptEdits", @"Accept edits", @"Edits files in the workspace without asking. Still asks before other commands."], @[@"plan", @"Plan", @"Reads and plans, but changes nothing until you approve."],
             @[@"auto", @"Auto", @"Claude checks each action itself: runs the lower-risk ones and blocks the rest."], @[@"dontAsk", @"Don't ask", @"Never asks. Refuses everything your allow rules don't cover."], @[@"bypassPermissions", @"Bypass", @"No checks at all. Dangerous on this iPad. This chat only."]];
}
UIColor *KDModeColor(NSString *m) { return [m isEqual:@"plan"] ? KDHex(0x5FB8AC) : [m isEqual:@"acceptEdits"] ? KDBlue() : [m isEqual:@"bypassPermissions"] ? KDRed() : [m isEqual:@"auto"] ? KDYellow() : KDText(); }
static NSString *modeName(NSString *m) { for (NSArray *x in KDModes()) if ([x[0] isEqual:m]) return x[1]; return m; }
NSString *KDClaudeDir(void) {
#ifdef KD_TEST
    if (getenv("CLAUDE_CONFIG_DIR")) return @(getenv("CLAUDE_CONFIG_DIR"));
#endif
    return KD_HOME @"/.claude";
}

@implementation KDSettings
+ (NSDictionary *)read:(NSString *)p error:(NSString **)err {
    if (![NSFileManager.defaultManager fileExistsAtPath:p]) return @{}; NSData *d = [NSData dataWithContentsOfFile:p]; if (d && !d.length) return @{}; id o = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil;
    if (!DICT(o)) { if (err) *err = [NSString stringWithFormat:@"%@ can't be read as JSON. Open it from the Control panel and correct it first.", KDShortPath(p)]; return nil; } return o;
}
+ (NSString *)edit:(NSString *)p op:(NSString *)op args:(NSArray *)args {
    // JavaScript, because NSJSONSerialization would shuffle the user's keys
    static NSString *js = @"function edit(text,op,a){const o=text.trim()?JSON.parse(text):{};const m=text.match(/^\\s*\\{\\r?\\n([ \\t]+)/);const K=['allow','ask','deny'];"
        "const sub=(k)=>{if(o[k]===undefined)o[k]={};if(typeof o[k]!=='object'||o[k]===null||Array.isArray(o[k]))throw Error(k+' is not an object');return o[k]};const list=(d,k)=>{if(d[k]===undefined)d[k]=[];if(!Array.isArray(d[k]))throw Error(k+' is not a list');return d[k]};"
        "const take=(d,k,v)=>{if(d[k]===undefined)return;const l=list(d,k),n=l.filter(x=>x!==v);if(n.length===l.length)return;if(n.length)d[k]=n;else delete d[k]};"
        "if(op==='rule'){const p=sub('permissions');for(const k of K)if(k!==a[0])take(p,k,a[1]);if(a[0]){const l=list(p,a[0]);if(!l.includes(a[1]))l.push(a[1])}}"
        "else if(op==='dir'){const p=sub('permissions');if(a[1]){const l=list(p,'additionalDirectories');if(!l.includes(a[0]))l.push(a[0])}else take(p,'additionalDirectories',a[0])}"
        "else if(op==='mode'){sub('permissions').defaultMode=a[0]}"
        "else if(op==='auto'){const d=sub('autoMode');if(a[2]){if(d[a[0]]===undefined||!d[a[0]].length)d[a[0]]=['$defaults'];const l=list(d,a[0]);if(!l.includes(a[1]))l.push(a[1])}else take(d,a[0],a[1]);if(d[a[0]]&&d[a[0]].every(x=>x==='$defaults'))delete d[a[0]]}"
        "else if(op==='builtins'){const d=sub('autoMode');take(d,a[0],'$defaults');if(a[1]&&d[a[0]])d[a[0]].unshift('$defaults');if(d[a[0]]&&d[a[0]].every(x=>x==='$defaults'))delete d[a[0]]}"
        "else throw Error('unknown edit');for(const k of ['permissions','autoMode'])if(o[k]&&!Object.keys(o[k]).length)delete o[k];return JSON.stringify(o,null,m?m[1]:2)+'\\n'}";
    NSString *err = nil; if (![self read:p error:&err]) return err; NSFileManager *fm = NSFileManager.defaultManager; NSString *real = p.stringByResolvingSymlinksInPath; BOOL there = [fm fileExistsAtPath:real]; NSString *text = there ? [NSString stringWithContentsOfFile:real encoding:NSUTF8StringEncoding error:nil] : @""; if (!text) return [@"Could not read " stringByAppendingString:KDShortPath(p)];
    JSContext *c = [JSContext new]; __block NSString *bad = nil; c.exceptionHandler = ^(JSContext *x, JSValue *e) { bad = e.toString; }; [c evaluateScript:js]; JSValue *v = [c[@"edit"] callWithArguments:@[text, op, args]]; if (bad || !v.isString) return [NSString stringWithFormat:@"%@: %@", KDShortPath(p), bad ?: @"edit failed"];
    NSError *e = nil; NSNumber *perm = there ? [fm attributesOfItemAtPath:real error:nil][NSFilePosixPermissions] : nil; [fm createDirectoryAtPath:real.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil]; if (![v.toString writeToFile:real atomically:YES encoding:NSUTF8StringEncoding error:&e]) return e.localizedDescription ?: @"Could not save";
    if (perm) [fm setAttributes:@{NSFilePosixPermissions: perm} ofItemAtPath:real error:nil]; return nil;
}
@end

@implementation KDPermsVC { UIScrollView *_scroll, *_tabScroll; UIStackView *_tabs, *_body, *_list; UITextField *_find; NSString *_error, *_note; }
static NSString *const B[7] = {nil, nil, @"allow", @"ask", @"deny", nil, nil};
- (void)viewDidLoad {
    [super viewDidLoad]; self.title = @"Permissions"; self.view.backgroundColor = KDBg(); _scroll = [UIScrollView new]; _scroll.alwaysBounceVertical = YES; _scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag; _tabScroll = [UIScrollView new]; _tabScroll.showsHorizontalScrollIndicator = NO; _tabs = [UIStackView new]; _tabs.spacing = 4; _body = [UIStackView new]; _body.axis = UILayoutConstraintAxisVertical; _body.spacing = 6;
    UIView *rule = [UIView new]; rule.backgroundColor = KDLine(); for (UIView *v in @[_scroll, _tabScroll, rule]) { v.translatesAutoresizingMaskIntoConstraints = NO; [self.view addSubview:v]; } _body.translatesAutoresizingMaskIntoConstraints = _tabs.translatesAutoresizingMaskIntoConstraints = NO; [_scroll addSubview:_body]; [_tabScroll addSubview:_tabs]; UILayoutGuide *g = self.view.safeAreaLayoutGuide, *c = _scroll.contentLayoutGuide, *t = _tabScroll.contentLayoutGuide;
    NSLayoutConstraint *full = [_body.widthAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.widthAnchor constant:-36]; full.priority = 900;
    [NSLayoutConstraint activateConstraints:@[[_tabScroll.topAnchor constraintEqualToAnchor:g.topAnchor constant:12], [_tabScroll.leadingAnchor constraintEqualToAnchor:g.leadingAnchor], [_tabScroll.trailingAnchor constraintEqualToAnchor:g.trailingAnchor], [_tabScroll.heightAnchor constraintEqualToAnchor:_tabs.heightAnchor], [_tabs.topAnchor constraintEqualToAnchor:t.topAnchor], [_tabs.bottomAnchor constraintEqualToAnchor:t.bottomAnchor], [_tabs.leadingAnchor constraintEqualToAnchor:t.leadingAnchor constant:14], [_tabs.trailingAnchor constraintEqualToAnchor:t.trailingAnchor constant:-14],
        [rule.topAnchor constraintEqualToAnchor:_tabScroll.bottomAnchor constant:12], [rule.leadingAnchor constraintEqualToAnchor:g.leadingAnchor], [rule.trailingAnchor constraintEqualToAnchor:g.trailingAnchor], [rule.heightAnchor constraintEqualToConstant:1],
        [_scroll.topAnchor constraintEqualToAnchor:rule.bottomAnchor], [_scroll.leadingAnchor constraintEqualToAnchor:g.leadingAnchor], [_scroll.trailingAnchor constraintEqualToAnchor:g.trailingAnchor], [_scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_body.topAnchor constraintEqualToAnchor:c.topAnchor constant:16], [_body.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:18], [_body.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-18], [_body.bottomAnchor constraintEqualToAnchor:c.bottomAnchor constant:-40], full, [_body.widthAnchor constraintLessThanOrEqualToConstant:860]]];
    _find = [UITextField new]; _find.font = KDMono(14, NO); _find.textColor = KDText(); _find.attributedPlaceholder = KDStr(@"⌕ type to search", GREY); _find.autocorrectionType = UITextAutocorrectionTypeNo; _find.autocapitalizationType = UITextAutocapitalizationTypeNone; _find.clearButtonMode = UITextFieldViewModeWhileEditing; _find.keyboardAppearance = UIKeyboardAppearanceDark; [_find.heightAnchor constraintEqualToConstant:38].active = YES; [_find addTarget:self action:@selector(fill) forControlEvents:UIControlEventEditingChanged];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(load)]; [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(modeChanged) name:@"KDMode" object:nil]; [self redraw];
}
- (void)viewWillAppear:(BOOL)a { [super viewWillAppear:a]; [self redraw]; [self load]; }
- (void)modeChanged { if (_page == 0) [self redraw]; if (self.view.window) [self load]; }
- (void)setPage:(NSInteger)p { _page = p; _find.text = nil; if (self.isViewLoaded) { [self redraw]; [_scroll setContentOffset:CGPointZero animated:NO]; } }
#pragma mark Data
- (KDChatVC *)chat { return KDRoot.shared.chat; }
- (NSString *)cwd { return self.chat.session.cwd ?: KD_HOME; }
- (NSString *)userFile { return [KDClaudeDir() stringByAppendingPathComponent:@"settings.json"]; }
- (NSArray<NSArray *> *)files {   // each: @[source, words, path]. In the home folder, project and user settings are the same file.
    NSString *d = [self.cwd stringByAppendingPathComponent:@".claude"], *p = [d stringByAppendingPathComponent:@"settings.json"]; NSMutableArray *a = [NSMutableArray arrayWithObject:@[@"localSettings", @"This project, only you", [d stringByAppendingPathComponent:@"settings.local.json"]]];
    if (![p.stringByResolvingSymlinksInPath isEqual:self.userFile.stringByResolvingSymlinksInPath]) [a addObject:@[@"projectSettings", @"This project, shared with others", p]]; [a addObject:@[@"userSettings", @"All projects", self.userFile]]; return a;
}
- (void)load {
    KDChatVC *c = self.chat; [c ensureStarted]; __weak typeof(self) w = self;
    [c.session control:@{@"subtype": @"list_permission_rules"} done:^(NSDictionary *r, NSString *e) { typeof(self) s = w; if (!s || c != s.chat) return; s->_error = e; if (DICT(r[@"state"])) s.state = r[@"state"]; NSMutableArray *m = [NSMutableArray array]; for (NSString *k in @[@"errors", @"settingsErrors"]) for (id x in LIST(r[k])) [m addObject:STRING(DICT(x)[@"message"]) ?: [x description]]; s->_note = m.count ? [m componentsJoinedByString:@"\n"] : nil; [s redraw]; }];
    if (!_builtins) KDRun([KDQuote(KD_CLAUDE) stringByAppendingString:@" auto-mode defaults 2>/dev/null"], nil, nil, ^(int st, NSString *o) { typeof(self) s = w; id d = [NSJSONSerialization JSONObjectWithData:[o dataUsingEncoding:NSUTF8StringEncoding] ?: NSData.data options:0 error:nil]; if (s && DICT(d)) { s.builtins = d; if (s.page == 5) [s redraw]; } });
}
- (BOOL)save:(NSString *)file op:(NSString *)op args:(NSArray *)args { NSString *e = [KDSettings edit:file op:op args:args]; if (e) KDAlert(self, @"Couldn't save", e); return !e; }
- (BOOL)has:(NSString *)rule behavior:(NSString *)b { for (NSDictionary *x in LIST(_state[@"rules"])) if ([x[@"rule"] isEqual:rule] && [x[@"behavior"] isEqual:b]) return YES; return NO; }
- (NSArray *)fileFor:(NSString *)src { NSArray *a = self.files; for (NSArray *f in a) if ([f[0] isEqual:src]) return f; return [src isEqual:@"projectSettings"] ? a.lastObject : nil; }   // home folder
/// Claude Code watches the settings files; look again until it has the change, and say so if it never comes.
- (void)settle:(BOOL (^)(void))ok tries:(int)n {
    __weak typeof(self) w = self; [self load]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ typeof(self) s = w; if (!s || ok()) return; if (n > 1) [s settle:ok tries:n - 1]; else if (s.view.window && !s.presentedViewController) KDAlert(s, @"Saved, but not in use yet", @"The settings file was changed, but this chat hasn't picked it up. Close the chat and open it again to be sure."); });
}
- (void)add:(NSString *)rule behavior:(NSString *)b file:(NSString *)path { if (![self save:path op:@"rule" args:@[b, rule]]) return; __weak typeof(self) w = self; [self settle:^BOOL{ return !w || [w has:rule behavior:b]; } tries:6]; }
- (void)remove:(NSString *)rule file:(NSString *)path { if (![self save:path op:@"rule" args:@[NSNull.null, rule]]) return; __weak typeof(self) w = self;
    [self settle:^BOOL{ typeof(self) s = w; if (!s) return YES; for (NSDictionary *x in LIST(s.state[@"rules"])) if ([x[@"rule"] isEqual:rule] && [[s fileFor:x[@"source"]][2] isEqual:path]) return NO; return YES; } tries:6]; }
- (void)addFolder:(NSString *)dir file:(NSString *)path { if (![self save:path op:@"dir" args:@[dir, @YES]]) return; __weak typeof(self) w = self; [self settle:^BOOL{ if (!w) return YES; for (NSDictionary *x in LIST(w.state[@"workspaceDirectories"])) if ([[x[@"path"] stringByResolvingSymlinksInPath] isEqual:dir.stringByResolvingSymlinksInPath]) return YES; return NO; } tries:6]; }
#pragma mark Pieces
- (UILabel *)text:(NSString *)t color:(UIColor *)c in:(UIStackView *)s { UILabel *l = [UILabel new]; l.numberOfLines = 0; l.attributedText = KDStr(t, c); [s addArrangedSubview:l]; return l; }
- (void)head:(NSString *)t { UIView *l = _body.arrangedSubviews.lastObject; if (l) [_body setCustomSpacing:24 afterView:l]; UILabel *x = [UILabel new]; x.attributedText = KDStrB(t, KDOrange()); [_body addArrangedSubview:x]; }
- (UIButton *)row:(NSString *)t color:(UIColor *)c detail:(NSString *)d in:(UIStackView *)s tap:(void (^)(void))tap {
    UIButton *b = KDButton(t, c, tap ?: ^{}); UIButtonConfiguration *k = b.configuration; k.titleTextAttributesTransformer = nil; k.attributedTitle = KDStr(t, c); if (d.length) k.attributedSubtitle = [[NSAttributedString alloc] initWithString:d attributes:@{NSFontAttributeName: KDMono(12, NO), NSForegroundColorAttributeName: KDDim()}];
    k.titleLineBreakMode = k.subtitleLineBreakMode = NSLineBreakByWordWrapping; k.titlePadding = 3; k.titleAlignment = UIButtonConfigurationTitleAlignmentLeading; b.configuration = k; b.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading; b.userInteractionEnabled = tap != nil; [s addArrangedSubview:b]; return b;
}
- (void)sheet:(NSString *)t message:(NSString *)m options:(NSArray<NSArray *> *)o { UIAlertController *a = [UIAlertController alertControllerWithTitle:t message:m preferredStyle:UIAlertControllerStyleAlert]; for (NSArray *x in o) { void (^b)(void) = x[1]; [a addAction:[UIAlertAction actionWithTitle:x[0] style:x.count > 2 ? UIAlertActionStyleDestructive : UIAlertActionStyleDefault handler:^(UIAlertAction *z) { b(); }]]; } [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]]; [self presentViewController:a animated:YES completion:nil]; }
- (void)pickFile:(NSString *)what done:(void (^)(NSString *))d { NSMutableArray *o = [NSMutableArray array]; NSMutableString *m = [NSMutableString string]; for (NSArray *f in self.files) { [o addObject:@[f[1], ^{ d(f[2]); }]]; [m appendFormat:@"%@%@: %@", m.length ? @"\n" : @"", f[1], KDShortPath(f[2])]; } [self sheet:[NSString stringWithFormat:@"Where should %@ be saved?", what] message:m options:o]; }
#pragma mark Pages
- (void)redraw {
    if (!self.isViewLoaded) return; __weak typeof(self) w = self; BOOL typing = _find.isFirstResponder; if (typing && _page >= 2 && _page <= 4) { [self fill]; return; }
    for (UIStackView *s in @[_tabs, _body]) for (UIView *v in s.arrangedSubviews.copy) [v removeFromSuperview]; NSArray *n = @[@"Mode", @"Recently blocked", @"Allow", @"Ask", @"Deny", @"Auto mode", @"Workspace"];
    for (NSInteger i = 0; i < 7; i++) { BOOL on = i == _page; UIButton *b = KDButton(n[i], on ? UIColor.blackColor : KDText(), ^{ w.page = i; }); UIButtonConfiguration *c = b.configuration; c.background.backgroundColor = on ? KDBlue() : UIColor.clearColor; c.background.strokeWidth = 0; c.background.cornerRadius = 0; b.configuration = c; if (on) b.accessibilityTraits |= UIAccessibilityTraitSelected; [_tabs addArrangedSubview:b]; if (on) dispatch_async(dispatch_get_main_queue(), ^{ typeof(self) s = w; [s->_tabScroll layoutIfNeeded]; if (b.window) [s->_tabScroll scrollRectToVisible:CGRectInset(b.frame, -14, 0) animated:NO]; }); }
    if (_page == 0) [self modePage]; else if (_page == 5) [self autoPage]; else if (!_state) [self text:_error ? [@"Couldn't load the rules: " stringByAppendingString:_error] : @"✻ Loading…" color:_error ? KDRed() : GREY in:_body]; else if (_page == 1) [self blockedPage]; else if (_page == 6) [self workspacePage]; else [self rulesPage];
    if (_note && _page) { [self head:@"Some settings are being ignored"]; [self text:_note color:KDYellow() in:_body]; }
}
- (void)modePage {
    __weak typeof(self) w = self; KDChatVC *c = self.chat; NSString *now = c.session.mode ?: @"default"; [self text:@"How Claude asks for permission in this chat. Applies right away." color:GREY in:_body];
    for (NSArray *m in KDModes()) { BOOL on = [m[0] isEqual:now]; UIButton *b = [self row:[NSString stringWithFormat:@"%@ %@", on ? @"●" : @"○", m[1]] color:on ? KDModeColor(m[0]) : KDText() detail:[@"  " stringByAppendingString:m[2]] in:_body tap:^{ [c setMode:m[0]]; [w redraw]; }]; if (on) { UIButtonConfiguration *k = b.configuration; k.background.strokeColor = KDModeColor(m[0]); b.configuration = k; b.accessibilityTraits |= UIAccessibilityTraitSelected; } }
    [self text:@"New chats start in the mode you pick here, except Plan and Bypass." color:KDDim() in:_body]; [self head:@"Claude Code's default"]; NSString *d = STRING(DICT([KDSettings read:self.userFile error:nil][@"permissions"])[@"defaultMode"]);
    [self row:d ? modeName(d) : @"Not set" color:d ? KDModeColor(d) : KDText() detail:[@"Used by the terminal. Saved in " stringByAppendingString:KDShortPath(self.userFile)] in:_body tap:^{ NSMutableArray *o = [NSMutableArray array]; for (NSArray *m in KDModes()) if (![m[0] isEqual:@"bypassPermissions"]) [o addObject:@[m[1], ^{ if ([w save:w.userFile op:@"mode" args:@[m[0]]]) [w redraw]; }]]; [w sheet:@"Default mode" message:@"For new terminal sessions in all projects." options:o]; }];
}
- (void)blockedPage {
    NSArray *a = LIST(_state[@"blockedCalls"]); if (!a.count) { [self text:@"No recent blocks. Commands auto mode blocks will appear here." color:GREY in:_body]; return; }
    for (id x in a) { NSDictionary *d = DICT(x); if (!d) { [self row:[x description] color:KDText() detail:nil in:_body tap:nil]; continue; } NSString *t = nil; NSMutableArray *rest = [NSMutableArray array];   // the fields are not documented: show every readable one
        for (NSString *k in @[@"display", @"title", @"command", @"rule", @"toolName", @"tool_name"]) if (!t) t = STRING(d[k]); for (NSString *k in [d.allKeys sortedArrayUsingSelector:@selector(compare:)]) if (STRING(d[k]) && ![d[k] isEqual:t] && ![k.lowercaseString hasSuffix:@"id"]) [rest addObject:[NSString stringWithFormat:@"%@: %@", k, d[k]]]; [self row:t ?: @"Blocked call" color:KDYellow() detail:[rest componentsJoinedByString:@"\n"] in:_body tap:nil]; }
}
- (void)rulesPage {
    NSString *b = B[_page]; __weak typeof(self) w = self; [self text:_page == 2 ? @"Claude Code won't ask to use these tools." : _page == 3 ? @"Claude Code will always ask for confirmation before using these tools." : @"Claude Code will always refuse to use these tools." color:GREY in:_body];
    if ([_state[@"managedOnly"] boolValue]) [self text:@"Your organisation only allows its own rules, so rules you add have no effect." color:KDYellow() in:_body];
    [self row:@"+ Add a new rule…" color:KDOrange() detail:nil in:_body tap:^{ [w ask:b initial:@""]; }]; NSUInteger n = 0; for (NSDictionary *x in LIST(_state[@"rules"])) if ([x[@"behavior"] isEqual:b]) n++; if (n > 6 || _find.text.length) [_body addArrangedSubview:_find]; _list = [UIStackView new]; _list.axis = UILayoutConstraintAxisVertical; _list.spacing = 6; [_body addArrangedSubview:_list]; [self fill];
}
- (void)fill {
    for (UIView *v in _list.arrangedSubviews.copy) [v removeFromSuperview]; if (_page < 2 || _page > 4) return; NSString *b = B[_page], *q = _find.text; __weak typeof(self) w = self; NSMutableSet *seen = [NSMutableSet set]; NSString *off = [LIST(_state[@"offInAutoMode"]) description];
    for (NSDictionary *x in LIST(_state[@"rules"])) {
        NSString *r = STRING(x[@"rule"]), *src = STRING(x[@"source"]) ?: @""; if (!r || ![x[@"behavior"] isEqual:b]) continue; NSDictionary *d = DICT(x[@"description"]); NSString *say = [NSString stringWithFormat:@"%@%@%@", STRING(d[@"prefix"]) ?: @"", STRING(d[@"emphasis"]) ?: @"", STRING(d[@"suffix"]) ?: @""];
        if (q.length && ![r localizedCaseInsensitiveContainsString:q] && ![say localizedCaseInsensitiveContainsString:q]) continue; NSArray *file = [self fileFor:src];
        NSString *key = [NSString stringWithFormat:@"%@|%@", r, file ? file[2] : src]; if ([seen containsObject:key]) continue; [seen addObject:key]; BOOL mine = file && (!x[@"editability"] || [x[@"editability"] isEqual:@"persistent"]); NSString *at = file ? file[1] : [src isEqual:@"session"] ? @"This chat only" : [src isEqual:@"policySettings"] ? @"Set by your organisation" : src;
        [self row:r color:KDText() detail:[NSString stringWithFormat:@"%@%@%@%@", say, say.length ? @"\n" : @"", at, [off containsString:r] ? @" · off in auto mode" : @""] in:_list tap:mine ? ^{ [w tapped:r behavior:b file:file]; } : nil];
    }
    if (!_list.arrangedSubviews.count) [self text:q.length ? [NSString stringWithFormat:@"No rules match “%@”", q] : @"No rules yet." color:GREY in:_list];
}
- (void)tapped:(NSString *)r behavior:(NSString *)b file:(NSArray *)f {
    __weak typeof(self) w = self; NSMutableArray *o = [NSMutableArray arrayWithObject:@[@"Edit…", ^{ KDAsk(w, @"Edit rule", nil, r, ^(NSString *t) { t = [w clean:t]; if (!t || [t isEqual:r]) return; if ([w save:f[2] op:@"rule" args:@[NSNull.null, r]]) [w add:t behavior:b file:f[2]]; }); }]]; for (NSArray *m in @[@[@"allow", @"Move to Allow"], @[@"ask", @"Move to Ask"], @[@"deny", @"Move to Deny"]]) if (![m[0] isEqual:b]) [o addObject:@[m[1], ^{ [w add:r behavior:m[0] file:f[2]]; }]]; [o addObject:@[@"Delete rule", ^{ [w remove:r file:f[2]]; }, @1]];
    [self sheet:r message:[NSString stringWithFormat:@"%@\n%@", f[1], KDShortPath(f[2])] options:o];
}
- (NSString *)clean:(NSString *)t {   // Tool or Tool(what)
    t = [t stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; if (!t.length) return nil; if ([t rangeOfString:@"^[A-Za-z][\\w*.:-]*(\\(.+\\))?$" options:NSRegularExpressionSearch].location != NSNotFound) return t;
    dispatch_async(dispatch_get_main_queue(), ^{ KDAlert(self, @"That isn't a rule", @"Write a tool name, and optionally what it may do in brackets.\n\nBash(git status)\nBash(npm run:*)\nEdit(src/**)\nWebFetch(domain:example.com)"); }); return nil;
}
- (void)ask:(NSString *)b initial:(NSString *)i {
    __weak typeof(self) w = self; KDAsk(self, [b isEqual:@"allow"] ? @"New allow rule" : [b isEqual:@"ask"] ? @"New ask rule" : @"New deny rule", @"A tool name, and optionally what it may do.\n\nBash(git status) · one command\nBash(make:*) · starts with make\nEdit(src/**) · files in a folder\nWebFetch(domain:example.com)", i, ^(NSString *t) { NSString *r = [w clean:t]; if (r) [w pickFile:@"this rule" done:^(NSString *p) { [w add:r behavior:b file:p]; }]; });
}
- (void)autoPage {
    __weak typeof(self) w = self; [self text:@"Extra rules for auto mode, written as plain sentences. They are saved in your user settings, so they apply to all projects." color:GREY in:_body]; NSString *err = nil; NSDictionary *a = DICT([KDSettings read:self.userFile error:&err][@"autoMode"]); if (err) { [self text:err color:KDRed() in:_body]; return; }
    for (NSArray *s in @[@[@"allow", @"Soft allow", @"What auto mode may do without stopping."], @[@"soft_deny", @"Soft deny", @"What it blocks unless you clearly asked for it."], @[@"hard_deny", @"Hard deny", @"What it always blocks, even if you ask in the chat."], @[@"environment", @"Environment", @"Facts about you and your setup that help it judge."]]) {
        NSString *k = s[0]; NSArray *mine = LIST(a[k]), *built = LIST(_builtins[k]); BOOL on = !mine.count || [mine containsObject:@"$defaults"]; [self head:s[1]]; [self text:s[2] color:GREY in:_body];
        NSString *t = [NSString stringWithFormat:@"%@ Built-in rules%@ · %@", on ? @"✔︎" : @"○", built.count ? [NSString stringWithFormat:@" · %lu", (unsigned long)built.count] : @"", on ? @"on" : @"off"];
        [self row:t color:on ? KDText() : KDYellow() detail:nil in:_body tap:^{ NSMutableArray *o = [NSMutableArray array]; if (built.count) [o addObject:@[@"Read them", ^{ [w.navigationController pushViewController:[[KDEditorVC alloc] initWithTitle:s[1] text:KDStr([built componentsJoinedByString:@"\n\n"], KDText())] animated:YES]; }]]; if (!on) [o addObject:@[@"Turn on", ^{ if ([w save:w.userFile op:@"builtins" args:@[k, @YES]]) [w redraw]; }]]; else if (mine.count) [o addObject:@[@"Turn off, use only my rules", ^{ if ([w save:w.userFile op:@"builtins" args:@[k, @NO]]) [w redraw]; }, @1]]; [w sheet:s[1] message:on && mine.count ? @"Turning these off removes Claude Code's own protection in this section, in all projects." : @"Claude Code's own rules." options:o]; }];
        for (id x in mine) { NSString *r = STRING(x); if (!r || [r isEqual:@"$defaults"]) continue; [self row:r color:KDText() detail:nil in:_body tap:^{ [w sheet:s[1] message:r options:@[@[@"Edit…", ^{ KDAsk(w, @"Edit rule", nil, r, ^(NSString *n) { n = [n stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; if (n.length && ![n isEqual:r] && [w save:w.userFile op:@"auto" args:@[k, n, @YES]] && [w save:w.userFile op:@"auto" args:@[k, r, @NO]]) [w redraw]; }); }], @[@"Delete", ^{ if ([w save:w.userFile op:@"auto" args:@[k, r, @NO]]) [w redraw]; }, @1]]]; }]; }
        [self row:@"+ Add…" color:KDOrange() detail:nil in:_body tap:^{ KDAsk(w, s[1], s[2], @"", ^(NSString *n) { n = [n stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; if (n.length && ![n isEqual:@"$defaults"] && [w save:w.userFile op:@"auto" args:@[k, n, @YES]]) [w redraw]; }); }];
    }
}
- (void)workspacePage {
    __weak typeof(self) w = self; [self text:@"Claude Code can read files in the workspace, and make edits when auto-accept edits is on." color:GREY in:_body]; [self row:KDShortPath(STRING(_state[@"originalCwd"]) ?: self.cwd) color:KDText() detail:@"Started in" in:_body tap:nil]; NSMutableSet *shown = [NSMutableSet setWithObject:STRING(_state[@"originalCwd"]) ?: self.cwd];
    for (NSArray *f in self.files) for (id x in LIST(DICT([KDSettings read:f[2] error:nil][@"permissions"])[@"additionalDirectories"])) { NSString *d = STRING(x); if (!d) continue; [shown addObject:d]; [self row:KDShortPath(d) color:KDText() detail:f[1] in:_body tap:^{ [w sheet:KDShortPath(d) message:f[1] options:@[@[@"Remove folder", ^{ if ([w save:f[2] op:@"dir" args:@[d, @NO]]) [w settle:^BOOL{ for (NSDictionary *y in LIST(w.state[@"workspaceDirectories"])) if ([[y[@"path"] stringByResolvingSymlinksInPath] isEqual:d.stringByResolvingSymlinksInPath]) return NO; return YES; } tries:6]; }, @1]]]; }]; }
    for (NSDictionary *x in LIST(_state[@"workspaceDirectories"])) { NSString *d = STRING(DICT(x)[@"path"]); if (d && ![shown containsObject:d] && ![shown containsObject:KDShortPath(d)] && ![[shown valueForKey:@"stringByResolvingSymlinksInPath"] containsObject:d.stringByResolvingSymlinksInPath]) [self row:KDShortPath(d) color:KDText() detail:@"This chat only" in:_body tap:nil]; }
    [self row:@"+ Add folder…" color:KDOrange() detail:nil in:_body tap:^{ KDAsk(w, @"Add folder", @"Full path, for example /var/mobile/Documents", @"", ^(NSString *t) { t = [t stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; if (!t.length) return; if ([t isEqual:@"~"] || [t hasPrefix:@"~/"]) t = [KD_HOME stringByAppendingString:[t substringFromIndex:1]]; BOOL d = NO; if (![t hasPrefix:@"/"] || ![NSFileManager.defaultManager fileExistsAtPath:t isDirectory:&d] || !d) { dispatch_async(dispatch_get_main_queue(), ^{ KDAlert(w, @"No such folder", t); }); return; } [w pickFile:@"this folder" done:^(NSString *p) { [w addFolder:t file:p]; }]; }); }];
}
@end
