#import "KDRoot.h"
#import "KDTheme.h"
#import "KDChatVC.h"
#import "KDPanels.h"
#import "KDUsage.h"
#import "KDPerms.h"
#import "KDStore.h"
#import "KDUpdate.h"
#import "KDLook.h"
#import "KDMarkdown.h"
#import "KDModels.h"
#import <objc/runtime.h>
#import "KDSetup.h"
@interface KDSidebar : UITableViewController <UISearchResultsUpdating> - (void)reload; - (void)redraw; @property (copy) NSString *tab; @end
@implementation KDRoot { KDSidebar *_side; UINavigationController *_nav; NSMutableDictionary<NSString *, UIViewController *> *_tabs; __weak KDLook *_shown; }
static KDRoot *shared;
+ (instancetype)shared { return shared; }
- (instancetype)init {
    if (!(self = [super initWithStyle:UISplitViewControllerStyleDoubleColumn])) return nil; shared = self; _chats = [NSMutableArray array]; _tabs = [NSMutableDictionary dictionary]; self.preferredDisplayMode = UISplitViewControllerDisplayModeOneBesideSecondary; self.preferredSplitBehavior = UISplitViewControllerSplitBehaviorTile; self.minimumPrimaryColumnWidth = 270; self.maximumPrimaryColumnWidth = 320;
    _side = [[KDSidebar alloc] initWithStyle:UITableViewStylePlain]; [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(dress) name:@"KDModels" object:nil]; _nav = [UINavigationController new]; [self setViewController:[[UINavigationController alloc] initWithRootViewController:_side] forColumn:UISplitViewControllerColumnPrimary]; [self setViewController:_nav forColumn:UISplitViewControllerColumnSecondary]; return self;
}
- (void)place:(UIViewController *)v tab:(NSString *)t { [KDLook settle]; _side.tab = t; if (_nav.viewControllers.firstObject == v) [_nav popToRootViewControllerAnimated:NO]; else [_nav setViewControllers:@[v] animated:NO]; [self showColumn:UISplitViewControllerColumnSecondary]; [_side redraw]; [self dress]; }
/// The whole app wears the colours of the open chat. Screens that were hidden during a change catch up when they are shown.
- (void)dress {
    static char worn; KDLook *l = [KDModels lookOf:_chat.session.model]; UIViewController *v = _nav.viewControllers.firstObject; [KDLook wear:l]; BOOL now = _shown != l, move = now && _shown, late = v && objc_getAssociatedObject(v, &worn) != l; if (v) objc_setAssociatedObject(v, &worn, l, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    _shown = l; if (now || late) { UIWindow *a = self.viewIfLoaded.window, *b = _chat.viewIfLoaded.window; [a layoutIfNeeded]; NSMutableArray *w = [NSMutableArray array]; if (a) [w addObject:a]; if (b && b != a) [w addObject:b]; if (move && w.count) [KDLook change:w]; else { [KDLook settle]; for (UIWindow *x in w) [KDLook repaint:x]; } } else if (v.viewIfLoaded) KDBorders(v.view);
}
- (KDChatVC *)newChat:(NSString *)cwd { KDChatVC *c = [[KDChatVC alloc] initWithCwd:cwd ?: _chat.session.cwd ?: KD_HOME sessionId:nil path:nil]; [_chats insertObject:c atIndex:0]; [self showChat:c]; return c; }
- (void)openSession:(NSString *)sid cwd:(NSString *)cwd path:(NSString *)path {
    for (KDChatVC *c in _chats) if ([c.session.sessionId isEqual:sid]) { [self showChat:c]; return; }
    BOOL d = NO; if (![NSFileManager.defaultManager fileExistsAtPath:cwd isDirectory:&d] || !d) { KDAlert(self, @"Folder is gone", [NSString stringWithFormat:@"This conversation belongs to %@, which no longer exists.", KDShortPath(cwd)]); return; }
    KDChatVC *c = [[KDChatVC alloc] initWithCwd:cwd sessionId:sid path:path]; for (KDSaved *s in [KDStore scan]) if ([s.sessionId isEqual:sid]) c.chatTitle = s.title; [_chats insertObject:c atIndex:0]; [self showChat:c];
}
- (void)showChat:(KDChatVC *)c { _chat = c; c.lastUsed = NSDate.date; [self place:c tab:@"chat"]; }
- (void)closeChat:(KDChatVC *)c { __weak typeof(self) w = self; void (^go)(void) = ^{ typeof(self) s = w; [c stopProcess]; [s->_chats removeObject:c]; if (s->_chat == c) { if (s->_chats.firstObject) [s showChat:s->_chats.firstObject]; else [s newChat:c.session.cwd]; } [s chatChanged]; }; if (c.queued) KDConfirm(self, @"A message is still waiting", @"It hasn't been sent yet. Closing the chat drops it.", @"Close", go); else if (c.busy) KDConfirm(self, @"Claude is still working", @"Closing the chat stops it. The conversation is saved.", @"Close", go); else go(); }
- (void)show:(NSString *)t {
    if ([t isEqual:@"chat"]) { if (_chat) [self showChat:_chat]; else [self newChat:nil]; return; } UIViewController *v = _tabs[t];
    if ([t isEqual:@"files"]) v = [[KDFilesVC alloc] initWithPath:_chat.session.cwd ?: KD_HOME]; else if (!v) { v = [t isEqual:@"changes"] ? [[KDChangesVC alloc] initWithStyle:UITableViewStyleGrouped] : [t isEqual:@"control"] ? [KDControlVC new] : [t isEqual:@"device"] ? [KDDeviceVC new] : [t isEqual:@"usage"] ? [KDUsageVC new] : [t isEqual:@"permissions"] ? [KDPermsVC new] : [t isEqual:@"setup"] ? [KDSetupVC new] : [KDTerminalVC new]; _tabs[t] = v; } [self place:v tab:t];
}
- (void)usage:(NSInteger)page { [self show:@"usage"]; ((KDUsageVC *)_tabs[@"usage"]).page = page; }
- (void)permissions:(NSInteger)p { KDPermsVC *v = (id)_tabs[@"permissions"]; v.state = nil; [self show:@"permissions"]; ((KDPermsVC *)_tabs[@"permissions"]).page = p; }
- (void)terminal:(NSString *)c cwd:(NSString *)d { [self loadTerm]; [(KDTerminalVC *)_tabs[@"terminal"] run:c cwd:d]; [self show:@"terminal"]; }
- (void)typeInTerminal:(NSString *)c cwd:(NSString *)d { [self loadTerm]; [self show:@"terminal"]; [(KDTerminalVC *)_tabs[@"terminal"] insert:c cwd:d]; }
- (void)showFile:(NSString *)p {
    NSInteger n = 0; NSString *f = KDFileAt(p, KD_HOME, &n); BOOL dir = NO; if (!f) { KDAlert(self, @"This file isn't there any more", KDShortPath(p)); return; } [NSFileManager.defaultManager fileExistsAtPath:f isDirectory:&dir];
    KDFilesVC *v = [[KDFilesVC alloc] initWithPath:dir ? f : f.stringByDeletingLastPathComponent]; v.mark = dir ? nil : f.lastPathComponent; [self place:v tab:@"files"]; if (dir) return; KDEditorVC *e = [[KDEditorVC alloc] initWithPath:f]; e.line = n; [_nav pushViewController:e animated:NO];   // back leads to its folder
}
- (void)loadTerm { if (!_tabs[@"terminal"]) _tabs[@"terminal"] = [KDTerminalVC new]; }
- (void)restart {
    NSUInteger n = 0; BOOL queued = NO, term = [(KDTerminalVC *)_tabs[@"terminal"] working]; for (KDChatVC *c in _chats) { if (c.busy) n++; if (c.queued) queued = YES; }
    if (!n && !queued && !term) { [self restartNow]; return; } __weak typeof(self) w = self; NSMutableArray *m = [NSMutableArray array];
    if (n) [m addObject:n == 1 ? @"Claude is still working in a chat. Restarting stops it there; the conversation is saved." : [NSString stringWithFormat:@"Claude is still working in %lu chats. Restarting stops it there; the conversations are saved.", (unsigned long)n]];
    if (queued) [m addObject:@"A message is still waiting to be sent. It goes back into the prompt."]; if (term) [m addObject:@"A program is running in the terminal. Restarting ends it."];
    KDConfirm(self, @"Restart now?", [m componentsJoinedByString:@"\n\n"], @"Restart", ^{ [w restartNow]; });
}
- (void)restartNow {
    NSMutableArray *a = [NSMutableArray array]; for (KDChatVC *c in _chats) { NSDictionary *d = c.state; if (d) { if (c == _chat) { NSMutableDictionary *x = [d mutableCopy]; x[@"front"] = @YES; d = x; } [a addObject:d]; } }
    for (KDChatVC *c in _chats) [c stopProcess]; [(KDTerminalVC *)_tabs[@"terminal"] shutdown]; [KDUpdate restart:a];
}
- (BOOL)reopen {
    NSArray *a = KDUpdate.chatsToReopen; if (!a.count) return NO; KDChatVC *front = nil; NSMutableDictionary *saved = [NSMutableDictionary dictionary]; for (KDSaved *s in [KDStore scan]) saved[s.sessionId] = s;
    for (NSDictionary *d in a) {
        if (![d isKindOfClass:NSDictionary.class] || ![d[@"cwd"] isKindOfClass:NSString.class]) continue; KDSaved *s = d[@"id"] ? saved[d[@"id"]] : nil; BOOL dir = NO; if ((d[@"id"] && !s) || ![NSFileManager.defaultManager fileExistsAtPath:d[@"cwd"] isDirectory:&dir] || !dir) continue;
        KDChatVC *c = [[KDChatVC alloc] initWithCwd:d[@"cwd"] sessionId:s.sessionId path:s.path]; c.chatTitle = s.title; [c takeState:d]; [_chats addObject:c]; if (d[@"front"]) front = c;
    }
    if (!_chats.count) return NO; front = front ?: _chats.firstObject; front.welcome = KDUpdate.welcome; [self showChat:front]; return YES;
}
- (void)chatChanged { [_side reload]; }
- (void)makeRoomFor:(KDChatVC *)c { NSMutableArray<KDChatVC *> *r = [NSMutableArray array]; for (KDChatVC *x in _chats) if (x != c && x.session.running) [r addObject:x]; if (r.count < 2) return; [r sortUsingComparator:^NSComparisonResult(KDChatVC *a, KDChatVC *b) { return [a.lastUsed compare:b.lastUsed]; }]; for (KDChatVC *x in r) if (!x.busy) { [x stopProcess]; return; } }
- (NSArray *)keyCommands { return @[[UIKeyCommand commandWithTitle:@"New chat" image:nil action:@selector(kNew) input:@"n" modifierFlags:UIKeyModifierCommand propertyList:nil], [UIKeyCommand commandWithTitle:@"Terminal" image:nil action:@selector(kTerm) input:@"t" modifierFlags:UIKeyModifierCommand propertyList:nil], [UIKeyCommand commandWithTitle:@"Chat" image:nil action:@selector(kChat) input:@"1" modifierFlags:UIKeyModifierCommand propertyList:nil]]; }
- (void)kNew { [self newChat:nil]; } - (void)kTerm { [self show:@"terminal"]; } - (void)kChat { [self show:@"chat"]; }
- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }
@end

@implementation KDSidebar { NSArray<KDSaved *> *_all, *_show; UISearchController *_s; NSArray *_navs, *_rows; BOOL _loading, _again; NSMutableSet<NSString *> *_wide; }
- (void)viewDidLoad {
    [super viewDidLoad]; KDStyleTable(self.tableView); self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone; self.view.backgroundColor = KDPanel(); self.title = @"✻ Claude Deck"; _tab = _tab ?: @"chat"; _navs = @[@[@"chat", @"✻  Chat"], @[@"changes", @"±  Changes"], @[@"files", @"▤  Files"], @[@"terminal", @"❯  Terminal"], @[@"usage", @"▥  Usage"], @[@"permissions", @"◈  Permissions"], @[@"control", @"⚙︎  Control panel"], @[@"device", @"▦  Device"]]; [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(redraw) name:KDSetupChanged object:nil];
    _s = [[UISearchController alloc] initWithSearchResultsController:nil]; _s.searchResultsUpdater = self; _s.obscuresBackgroundDuringPresentation = NO; _s.hidesNavigationBarDuringPresentation = NO; _s.searchBar.placeholder = @"Search conversations"; self.navigationItem.searchController = _s; self.navigationItem.hidesSearchBarWhenScrolling = NO; __weak typeof(self) w = self;
    UIBarButtonItem *n = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"square.and.pencil"] menu:[UIMenu menuWithTitle:@"New chat" children:@[[UIAction actionWithTitle:@"In the current folder" image:[UIImage systemImageNamed:@"plus"] identifier:nil handler:^(UIAction *a) { [KDRoot.shared newChat:nil]; }], [UIAction actionWithTitle:@"In home (~)" image:[UIImage systemImageNamed:@"house"] identifier:nil handler:^(UIAction *a) { [KDRoot.shared newChat:KD_HOME]; }], [UIAction actionWithTitle:@"In /var/mobile" image:[UIImage systemImageNamed:@"ipad"] identifier:nil handler:^(UIAction *a) { [KDRoot.shared newChat:@"/private/var/mobile"]; }], [UIAction actionWithTitle:@"Choose a folder…" image:[UIImage systemImageNamed:@"folder"] identifier:nil handler:^(UIAction *a) { [KDRoot.shared show:@"files"]; }]]]]; n.accessibilityLabel = @"New chat"; self.navigationItem.rightBarButtonItem = n; self.refreshControl = [UIRefreshControl new]; [self.refreshControl addTarget:self action:@selector(reload) forControlEvents:UIControlEventValueChanged]; (void)w; [self reload];
}
- (void)updateSearchResultsForSearchController:(UISearchController *)s { [self redraw]; }
- (void)reload { [self redraw]; if (_loading) { _again = YES; return; } _loading = YES; __weak typeof(self) w = self; [KDStore list:^(NSArray<KDSaved *> *a) { typeof(self) s = w; if (!s) return; s->_loading = NO; s->_all = a; for (KDChatVC *c in KDRoot.shared.chats) for (KDSaved *x in a) if (!c.name && !c.session.fork && [x.sessionId isEqual:c.session.sessionId] && x.title.length) c.chatTitle = x.title; [s.refreshControl endRefreshing]; [s redraw]; if (s->_again) { s->_again = NO; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [w reload]; }); } }]; }
- (void)redraw { NSString *q = _s.searchBar.text; NSArray<KDSaved *> *f = q.length ? [_all filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(KDSaved *x, id b) { return [x.title localizedCaseInsensitiveContainsString:q] || [x.cwd localizedCaseInsensitiveContainsString:q]; }]] : _all; NSMutableArray *o = [NSMutableArray array]; for (KDSaved *x in [KDStore group:f ?: @[]]) { [o addObject:x]; if ([_wide containsObject:x.sessionId]) [o addObjectsFromArray:x.copies]; } _show = o; [self.tableView reloadData]; }
- (NSArray *)navs { return KDSetup.shared.needed || [_tab isEqual:@"setup"] ? [@[@[@"setup", @"◇  Setup"]] arrayByAddingObjectsFromArray:_navs] : _navs; }
- (BOOL)isCopy:(KDSaved *)s { return !s.copies; }
- (void)toggle:(KDSaved *)s { if (!_wide) _wide = [NSMutableSet set]; if ([_wide containsObject:s.sessionId]) [_wide removeObject:s.sessionId]; else [_wide addObject:s.sessionId]; [self redraw]; }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 3; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { if (!s) _rows = [self navs]; return s == 0 ? _rows.count : s == 1 ? KDRoot.shared.chats.count : _show.count; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return s == 0 ? nil : s == 1 ? @"Open" : @"History"; }
- (void)tableView:(UITableView *)t willDisplayHeaderView:(UITableViewHeaderFooterView *)v forSection:(NSInteger)s { v.textLabel.font = KDMono(12, YES); v.textLabel.textColor = KDOrange(); }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"s"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"s"]; c.backgroundColor = KDPanel(); c.textLabel.font = KDMono(p.section ? 13 : 15, NO); c.textLabel.textColor = KDText(); c.detailTextLabel.font = KDMono(11, NO); c.detailTextLabel.textColor = KDDim(); c.detailTextLabel.text = nil; c.detailTextLabel.lineBreakMode = NSLineBreakByTruncatingMiddle; UIView *b = [UIView new]; b.backgroundColor = KDLine(); c.selectedBackgroundView = b; c.accessoryView = nil;
    if (!p.section) { c.textLabel.text = _rows[p.row][1]; if ([_rows[p.row][0] isEqual:_tab]) { c.textLabel.textColor = KDOrange(); c.backgroundColor = KDSel(); } return c; }
    if (p.section == 1) { KDChatVC *x = KDRoot.shared.chats[p.row]; NSString *st = x.background ? @"in background" : x.waiting ? @"needs you" : x.busy ? @"working" : x.session.running ? @"ready" : @"paused"; NSMutableAttributedString *a = [[NSMutableAttributedString alloc] initWithString:@"● " attributes:@{NSForegroundColorAttributeName: x.waiting ? KDYellow() : x.busy || x.background ? KDOrange() : x.session.running ? KDGreen() : KDDim()}]; [a appendAttributedString:[[NSAttributedString alloc] initWithString:x.chatTitle ?: @"New chat"]]; c.textLabel.attributedText = a; c.detailTextLabel.text = [NSString stringWithFormat:@"%@ · %@", st, KDShortPath(x.session.cwd)]; if (x == KDRoot.shared.chat && [_tab isEqual:@"chat"]) c.backgroundColor = KDSel(); return c; }
    KDSaved *x = _show[p.row]; static NSRelativeDateTimeFormatter *f; if (!f) { f = [NSRelativeDateTimeFormatter new]; f.unitsStyle = NSRelativeDateTimeFormatterUnitsStyleAbbreviated; } BOOL copy = [self isCopy:x]; c.textLabel.text = copy ? [@"↳ " stringByAppendingString:x.title] : x.title; if (copy) c.textLabel.textColor = KDDim();
    c.detailTextLabel.text = [NSString stringWithFormat:@"%@%@ · %@", copy ? @"  older copy · " : @"", x.background ? @"working in background" : -x.date.timeIntervalSinceNow < 5 ? @"now" : [f localizedStringForDate:x.date relativeToDate:NSDate.date], KDShortPath(x.cwd)];
    if (x.copies.count) { __weak typeof(self) w = self; BOOL open = [_wide containsObject:x.sessionId]; UIButton *m = KDButton(open ? @"−" : [NSString stringWithFormat:@"+%lu", (unsigned long)x.copies.count], KDDim(), ^{ [w toggle:x]; }); m.accessibilityLabel = open ? @"Hide older copies" : @"Show older copies"; [m sizeToFit]; c.accessoryView = m; }
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p { [t deselectRowAtIndexPath:p animated:YES]; KDRoot *r = KDRoot.shared; if (!p.section) [r show:_rows[p.row][0]]; else if (p.section == 1) [r showChat:r.chats[p.row]]; else { KDSaved *s = _show[p.row]; [r openSession:s.sessionId cwd:s.cwd path:s.path]; } }
- (KDChatVC *)openChat:(KDSaved *)s { for (KDChatVC *c in KDRoot.shared.chats) if (!c.session.fork && [c.session.sessionId isEqual:s.sessionId]) return c; return nil; }
- (void)askName:(KDSaved *)s {
    KDChatVC *c = [self openChat:s]; if (c) { [c askNameFrom:self]; return; } __weak typeof(self) w = self;
    KDAskName(self, s.title, nil, ^(NSString *n) { [w name:s to:n]; });
}
- (void)name:(KDSaved *)s to:(NSString *)n {
    n = [KDStore cleanName:n]; if (!n.length) return; KDChatVC *c = [self openChat:s]; if (c) { [c nameChat:n]; return; } __weak typeof(self) w = self;
    [KDStore rename:s.sessionId to:n done:^(NSString *e) { if (e) KDAlert(w, @"Couldn't rename", e); [w reload]; }];
}
- (void)remove:(KDSaved *)s {
    NSUInteger n = s.copies.count; if (!n) { [self erase:@[s] ask:YES]; return; } __weak typeof(self) w = self;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Delete this conversation?" message:[NSString stringWithFormat:@"“%@” has %lu older cop%@. If you keep %@, the newest one takes its place in the list.\n\nThis can't be undone.", s.title, (unsigned long)n, n == 1 ? @"y" : @"ies", n == 1 ? @"it" : @"them"] preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Delete only this one" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) { [w erase:@[s] ask:NO]; }]]; [a addAction:[UIAlertAction actionWithTitle:n == 1 ? @"Delete it and the older copy" : [NSString stringWithFormat:@"Delete all %lu", (unsigned long)n + 1] style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) { [w erase:[@[s] arrayByAddingObjectsFromArray:s.copies] ask:NO]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]]; [self presentViewController:a animated:YES completion:nil];
}
- (void)erase:(NSArray<KDSaved *> *)list ask:(BOOL)ask {
    NSMutableArray *pids = [NSMutableArray array]; BOOL work = NO; __weak typeof(self) w = self;
    for (KDSaved *s in list) {
        for (KDChatVC *c in KDRoot.shared.chats) if ([c.session.sessionId isEqual:s.sessionId]) { KDAlert(self, list.count > 1 ? @"One of these is open" : @"This conversation is open", @"Close it first. Nothing was deleted."); return; }
        NSArray *p = nil; KDHold h = [KDStore holdOn:s.sessionId excluding:NSSet.set pids:&p]; if (h == KDHoldElsewhere) { KDAlert(self, list.count > 1 ? @"One of these is in use" : @"This conversation is in use", @"A terminal has it open. Nothing was deleted."); return; } if (h == KDHoldWorking) work = YES; [pids addObjectsFromArray:p];
    }
    void (^go)(void) = ^{ [KDStore end:pids done:^(BOOL ok) { NSError *e = nil; if (!ok) { KDAlert(w, @"Couldn't delete", @"Claude is still using it."); return; } for (KDSaved *s in list) if (![NSFileManager.defaultManager removeItemAtPath:s.path error:&e]) { KDAlert(w, @"Couldn't delete", e.localizedDescription); break; } [w reload]; }]; };
    if (ask || work) KDConfirm(self, work ? @"Claude is still working on it" : @"Delete this conversation?", work ? @"It carries on in the background. Deleting stops that, and can't be undone." : [NSString stringWithFormat:@"“%@”\n\nThis can't be undone.", list[0].title], @"Delete", go); else go();
}
// Swiping a chat and holding it offer the same things: @[title, symbol, destructive, block]
- (NSArray<NSArray *> *)actionsAt:(NSIndexPath *)p {
    __weak typeof(self) w = self;
    if (p.section == 1) { KDChatVC *c = KDRoot.shared.chats[p.row]; return @[@[@"Close", @"xmark", @NO, ^{ [KDRoot.shared closeChat:c]; }], @[@"Rename", @"pencil", @NO, ^{ [c askNameFrom:w]; }]]; }
    if (p.section == 2) { KDSaved *s = _show[p.row]; NSArray *all = @[@[@"Delete", @"trash", @YES, ^{ [w remove:s]; }], @[@"Rename", @"pencil", @NO, ^{ [w askName:s]; }], s.copies.count ? @[[_wide containsObject:s.sessionId] ? @"Hide copies" : @"Show copies", @"square.on.square", @NO, ^{ [w toggle:s]; }] : NSNull.null]; return [all filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(id x, id b) { return x != NSNull.null; }]]; }
    return nil;
}
- (UISwipeActionsConfiguration *)tableView:(UITableView *)t trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)p {
    NSMutableArray *o = [NSMutableArray array]; for (NSArray *a in [self actionsAt:p]) [o addObject:[UIContextualAction contextualActionWithStyle:[a[2] boolValue] ? UIContextualActionStyleDestructive : UIContextualActionStyleNormal title:a[0] handler:^(UIContextualAction *x, UIView *v, void (^d)(BOOL)) { d(![a[2] boolValue]); ((void (^)(void))a[3])(); }]];
    return o.count ? [UISwipeActionsConfiguration configurationWithActions:o] : nil;
}
- (UIContextMenuConfiguration *)tableView:(UITableView *)t contextMenuConfigurationForRowAtIndexPath:(NSIndexPath *)p point:(CGPoint)pt {
    NSMutableArray *o = [NSMutableArray array]; for (NSArray *a in [self actionsAt:p].reverseObjectEnumerator) { UIAction *x = [UIAction actionWithTitle:a[0] image:[UIImage systemImageNamed:a[1]] identifier:nil handler:^(UIAction *z) { ((void (^)(void))a[3])(); }]; if ([a[2] boolValue]) x.attributes = UIMenuElementAttributesDestructive; [o addObject:x]; }
    return o.count ? [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray *z) { return [UIMenu menuWithTitle:@"" children:o]; }] : nil;
}
@end
