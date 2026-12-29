#import "KDPanels.h"
#import "KDTheme.h"
#import "KDEffort.h"
#import "KDRoot.h"
#import "KDChatVC.h"
#import "KDProcess.h"
#import "KDModels.h"
#import "KDGit.h"
#import <mach/mach.h>
#import <sys/sysctl.h>
#import <sys/mount.h>
@interface KDRow : NSObject @property NSString *title, *detail; @property UIColor *color; @property (copy) void (^tap)(void); @end
@implementation KDRow @end
static KDRow *row(NSString *t, NSString *d, UIColor *c, void (^tap)(void)) { KDRow *r = [KDRow new]; r.title = t; r.detail = d; r.color = c; r.tap = tap; return r; }
@interface KDListVC : UITableViewController @property NSArray<NSArray *> *sections; - (void)show:(NSArray *)s; @end   // each: @[title, rows]
@implementation KDListVC
- (instancetype)init { return [super initWithStyle:UITableViewStyleInsetGrouped]; }
- (void)viewDidLoad { [super viewDidLoad]; KDStyleTable(self.tableView); }
- (void)show:(NSArray *)s { _sections = s; [self.tableView reloadData]; }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return _sections.count; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return [_sections[s][1] count]; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return _sections[s][0]; }
- (void)tableView:(UITableView *)t willDisplayHeaderView:(UITableViewHeaderFooterView *)v forSection:(NSInteger)s { v.textLabel.font = KDMono(13, YES); v.textLabel.textColor = KDOrange(); }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"r"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"r"]; KDRow *r = _sections[p.section][1][p.row]; c.backgroundColor = KDPanel(); c.textLabel.numberOfLines = 3; c.detailTextLabel.numberOfLines = 4;
    c.textLabel.font = KDMono(14, NO); c.textLabel.textColor = r.color ?: KDText(); c.textLabel.text = r.title; c.detailTextLabel.font = KDMono(12, NO); c.detailTextLabel.textColor = KDDim(); c.detailTextLabel.text = r.detail; c.accessoryType = r.tap ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone; c.selectionStyle = r.tap ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone; return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p { [t deselectRowAtIndexPath:p animated:YES]; KDRow *r = _sections[p.section][1][p.row]; if (r.tap) r.tap(); }
@end

@interface KDControlVC () <UISearchResultsUpdating> @property KDListVC *impl; @end
@implementation KDControlVC { NSArray *_mcp; NSString *_q; UISearchController *_s; NSArray *_sections; }
- (instancetype)init { return [super initWithStyle:UITableViewStyleInsetGrouped]; }
- (void)viewDidLoad {
    [super viewDidLoad]; [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(draw) name:@"KDEffort" object:nil]; [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(draw) name:@"KDMode" object:nil]; self.title = @"Control panel"; KDStyleTable(self.tableView); _impl = [KDListVC new]; self.tableView.dataSource = _impl; self.tableView.delegate = _impl;
    _s = [[UISearchController alloc] initWithSearchResultsController:nil]; _s.searchResultsUpdater = self; _s.obscuresBackgroundDuringPresentation = NO; _s.searchBar.placeholder = @"Search commands and settings"; self.navigationItem.searchController = _s; self.navigationItem.hidesSearchBarWhenScrolling = NO; self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(load)];
}
- (void)updateSearchResultsForSearchController:(UISearchController *)s { _q = s.searchBar.text.lowercaseString; [self draw]; }
- (void)viewWillAppear:(BOOL)a { [super viewWillAppear:a]; [self load]; }
- (void)load {
    KDChatVC *c = KDRoot.shared.chat; [c ensureStarted]; [self draw];
    [self mcp];
}
- (void)mcp {
    KDChatVC *c = KDRoot.shared.chat; __weak typeof(self) w = self;
    [c.session control:@{@"subtype": @"mcp_status"} done:^(NSDictionary *r, NSString *e) {
        typeof(self) s = w; if (!s) return; NSMutableArray *a = [NSMutableArray array];
        for (NSDictionary *x in r[@"mcpServers"]) { NSString *st = x[@"status"], *n = x[@"name"]; BOOL ok = [st isEqual:@"connected"], off = [st isEqual:@"disabled"]; [a addObject:row([NSString stringWithFormat:@"%@ %@", ok ? @"✔︎" : off ? @"○" : [st isEqual:@"pending"] ? @"…" : @"✘", n], [NSString stringWithFormat:@"%@%@", st, [x[@"tools"] isKindOfClass:NSArray.class] ? [NSString stringWithFormat:@" · %lu tools", (unsigned long)[x[@"tools"] count]] : @""], ok ? KDGreen() : off ? KDDim() : KDYellow(), ^{ [w server:n off:off]; })]; }
        [a addObject:row(@"+ Add or manage servers", @"Opens /mcp in the terminal", KDOrange(), ^{ [c openInTerminal:@"/mcp"]; })]; s->_mcp = a; [s draw]; BOOL pend = [r[@"connectorsPending"] boolValue]; for (NSDictionary *x in r[@"mcpServers"]) if ([x[@"status"] isEqual:@"pending"]) pend = YES;
        if (pend && s.view.window) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [w mcp]; }); }];
}
- (void)server:(NSString *)n off:(BOOL)off {
    __weak typeof(self) w = self; KDChatVC *c = KDRoot.shared.chat; UIAlertController *a = [UIAlertController alertControllerWithTitle:n message:nil preferredStyle:UIAlertControllerStyleAlert]; void (^h)(NSDictionary *, NSString *) = ^(NSDictionary *r, NSString *e) { if (e) KDAlert(w, @"That didn't work", e); [w mcp]; };
    [a addAction:[UIAlertAction actionWithTitle:@"Reconnect" style:0 handler:^(UIAlertAction *x) { [c.session control:@{@"subtype": @"mcp_reconnect", @"serverName": n} done:h]; }]]; [a addAction:[UIAlertAction actionWithTitle:off ? @"Enable" : @"Disable" style:0 handler:^(UIAlertAction *x) { [c.session control:@{@"subtype": @"mcp_toggle", @"serverName": n, @"enabled": @(off)} done:h]; }]]; [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]]; [self presentViewController:a animated:YES completion:nil];
}
- (void)form:(KDProvider *)p preset:(BOOL)b { __weak typeof(self) w = self; [self presentViewController:[[KDModelForm alloc] initWith:p preset:b done:^(KDProvider *n) {   // a running process keeps the old key; the next message starts a new one
        for (KDChatVC *c in KDRoot.shared.chats) if (!c.busy && [KDModels providerOf:c.session.model] == n) [c.session stop]; [KDRoot.shared chatChanged]; [w draw]; }] animated:YES completion:nil]; }
- (void)provider:(KDProvider *)p preset:(BOOL)b {
    __weak typeof(self) w = self; UIAlertController *a = [UIAlertController alertControllerWithTitle:p.name message:p.url preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:b ? @"Change the key" : @"Edit" style:0 handler:^(UIAlertAction *x) { [w form:p preset:b]; }]]; [a addAction:[UIAlertAction actionWithTitle:@"Remove" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) { [w removeProvider:p]; }]]; [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]]; [self presentViewController:a animated:YES completion:nil];
}
- (void)removeProvider:(KDProvider *)p {
    for (KDChatVC *c in KDRoot.shared.chats) if ([KDModels providerOf:c.session.model] == p && c.busy) { KDAlert(self, @"It is still working", [NSString stringWithFormat:@"A chat with %@ is busy. Wait for it to finish or stop it first.", p.name]); return; }
    [KDModels remove:p.pid]; for (KDChatVC *c in KDRoot.shared.chats) if ([c.session.model hasPrefix:[NSString stringWithFormat:@"other/%@/", p.pid]]) [c setModel:[NSUserDefaults.standardUserDefaults stringForKey:@"model"] ?: @"default"]; [self draw];
}
- (void)signIn { __weak typeof(self) w = self; [self presentViewController:[[KDGitForm alloc] initDone:^{ [w draw]; KDToast(KDRoot.shared.view, @"Signed in. Git can push now."); }] animated:YES completion:nil]; }
- (void)gitHub {
    __weak typeof(self) w = self; UIAlertController *a = [UIAlertController alertControllerWithTitle:KDGit.login message:@"Signing out removes the token from this iPad. It keeps existing on GitHub until you delete it there." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Use a new token" style:0 handler:^(UIAlertAction *x) { [w signIn]; }]]; [a addAction:[UIAlertAction actionWithTitle:@"See your tokens on GitHub" style:0 handler:^(UIAlertAction *x) { [UIApplication.sharedApplication openURL:[NSURL URLWithString:KDGitTokens] options:@{} completionHandler:nil]; }]]; [a addAction:[UIAlertAction actionWithTitle:@"Sign out" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) { [KDGit signOut:^{ [w draw]; }]; }]]; [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]]; [self presentViewController:a animated:YES completion:nil];
}
- (KDRow *)gitRow {
    __weak typeof(self) w = self; NSString *n = KDGit.login; if (!n) return row(@"Sign in to GitHub", @"So git can push from the terminal", KDOrange(), ^{ [w signIn]; }); NSDate *e = KDGit.expires; double left = e ? e.timeIntervalSinceNow : 1e9; NSString *d = e ? [NSDateFormatter localizedStringFromDate:e dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterNoStyle] : nil;
    return left < 0 ? row([@"✘ " stringByAppendingString:n], [NSString stringWithFormat:@"The token ended on %@. Make a new one", d], KDRed(), ^{ [w signIn]; }) : row([@"✔︎ " stringByAppendingString:n], [@"Git can push from the terminal" stringByAppendingString:d ? [@" · token ends " stringByAppendingString:d] : @""], left < 7 * 86400 ? KDYellow() : KDGreen(), ^{ [w gitHub]; });
}
- (void)edit:(NSString *)p {
    __weak typeof(self) w = self; void (^open)(void) = ^{ [w.navigationController pushViewController:[[KDEditorVC alloc] initWithPath:p] animated:YES]; }; if ([NSFileManager.defaultManager fileExistsAtPath:p]) { open(); return; }
    KDConfirm(self, @"File doesn't exist yet", KDShortPath(p), @"Create it", ^{ NSError *e; [NSFileManager.defaultManager createDirectoryAtPath:p.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil]; if ([[p.pathExtension isEqual:@"json"] ? @"{}\n" : @"" writeToFile:p atomically:YES encoding:4 error:&e]) open(); else KDAlert(w, @"Couldn't create it", e.localizedDescription); });
}
- (void)draw {
    KDRoot *R = KDRoot.shared; KDChatVC *c = R.chat; KDSession *S = c.session; __weak typeof(self) w = self; NSMutableArray *out = [NSMutableArray array]; NSArray *wait = @[row(@"Loading…", nil, KDDim(), nil)]; NSString *cwd = S.cwd ?: KD_HOME; void (^term)(NSString *) = ^(NSString *x) { [c openInTerminal:x]; };
    [out addObject:@[@"THIS CHAT", @[row([@"Model: " stringByAppendingString:[KDModels isOther:S.model] ? [c modelName] : S.model ?: @"default"], nil, nil, ^{ [c pickModel]; }), row([NSString stringWithFormat:@"Effort: %@%@", S.effort ?: @"default", S.ultracode ? @" + ultracode" : @""], nil, S.ultracode || S.effort ? KDEffortColor(S.ultracode ? @"ultracode" : S.effort) : nil, ^{ [c pickEffort]; }), row([@"Permission mode: " stringByAppendingString:S.mode ?: @"default"], nil, nil, ^{ [c pickMode]; }), row(@"Permission rules", @"Allow, ask, deny, auto mode and workspace", nil, ^{ [R permissions:2]; }), row(@"Folder", KDShortPath(cwd), nil, nil)]]];
    NSMutableArray *om = [NSMutableArray array]; BOOL deep = NO; for (KDProvider *p in KDModels.providers) { BOOL ds = [p.pid isEqual:@"deepseek"]; if (ds) deep = YES; NSMutableArray *t = [NSMutableArray array]; for (NSString *m in p.models) [t addObject:[KDModels titleOf:[NSString stringWithFormat:@"other/%@/%@", p.pid, m]]]; [om addObject:row(p.name, [t componentsJoinedByString:@", "], KDGreen(), ^{ [w provider:p preset:ds]; })]; }
    if (!deep) [om addObject:row(@"+ Add DeepSeek", @"Needs an API key from DeepSeek", KDOrange(), ^{ [w form:KDModels.deepSeek preset:YES]; })]; [om addObject:row(@"+ Add another model", @"Any service with an address for Claude Code", KDOrange(), ^{ [w form:[KDProvider new] preset:NO]; })]; [out addObject:@[@"OTHER MODELS", om]]; [out addObject:@[@"GITHUB", @[self.gitRow]]];
    [out addObject:@[@"USAGE", @[row(@"Plan limits and cost", @"Session and week limits, what uses them, this chat's cost", KDBlue(), ^{ [R usage:0]; }), row(@"Context window", @"What fills this chat's context", KDBlue(), ^{ [R usage:1]; }), row(@"Stats", @"Activity over the last year", KDBlue(), ^{ [R usage:2]; })]]]; [out addObject:@[@"MCP SERVERS", _mcp ?: wait]];
    NSMutableArray *cmds = [NSMutableArray array]; for (NSDictionary *x in c.info[@"commands"]) { NSString *n = x[@"name"]; if (![n isKindOfClass:NSString.class] || [n hasPrefix:@"__"]) continue; BOOL arg = [x[@"argumentHint"] length] > 0; [cmds addObject:row([@"/" stringByAppendingString:n], x[@"description"], KDBlue(), ^{ [R show:@"chat"]; if (arg) [c insert:[NSString stringWithFormat:@"/%@ ", n]]; else [c send:[@"/" stringByAppendingString:n]]; })]; }
    [out addObject:@[@"COMMANDS AND SKILLS", cmds.count ? cmds : wait]];
    NSMutableArray *ag = [NSMutableArray array]; for (NSDictionary *x in c.info[@"agents"]) if ([x isKindOfClass:NSDictionary.class]) { NSString *n = [x[@"name"] description]; [ag addObject:row(n, [x[@"description"] description], nil, ^{ [R show:@"chat"]; [c insert:[NSString stringWithFormat:@"Use the %@ agent to ", n]]; })]; } if (ag.count) [out addObject:@[@"AGENTS", ag]];
    NSString *cl = KD_HOME @"/.claude"; KDRow *(^file)(NSString *, NSString *) = ^(NSString *t, NSString *p) { return row(t, KDShortPath(p), nil, ^{ [w edit:p]; }); };
    [out addObject:@[@"CONFIGURATION FILES", @[file(@"Your CLAUDE.md", [cl stringByAppendingPathComponent:@"CLAUDE.md"]), file(@"Project CLAUDE.md", [cwd stringByAppendingPathComponent:@"CLAUDE.md"]), file(@"User settings", [cl stringByAppendingPathComponent:@"settings.json"]), file(@"Project settings", [cwd stringByAppendingPathComponent:@".claude/settings.json"]), file(@"Local project settings", [cwd stringByAppendingPathComponent:@".claude/settings.local.json"]), file(@"Project MCP servers", [cwd stringByAppendingPathComponent:@".mcp.json"]), row(@"Skills, agents and commands folder", @"~/.claude", nil, ^{ [w.navigationController pushViewController:[[KDFilesVC alloc] initWithPath:cl] animated:YES]; })]]];
    NSMutableArray *tr = [NSMutableArray array]; for (NSArray *x in @[@[@"/config", @"All settings"], @[@"/hooks", @"Hooks"], @[@"/plugin", @"Plugins and marketplaces"], @[@"/agents", @"Create and manage agents"], @[@"/memory", @"Memory files"], @[@"/rewind", @"Rewind the conversation"], @[@"/output-style", @"Output style"], @[@"/status", @"Account and connection"], @[@"/doctor", @"Check this installation"], @[@"/login", @"Sign in or switch account"]]) [tr addObject:row(x[0], x[1], nil, ^{ term(x[0]); })]; [out addObject:@[@"OPENS IN THE TERMINAL", tr]];
    if (_q.length) { NSMutableArray *f = [NSMutableArray array]; for (NSArray *s in out) { NSArray *r = [s[1] filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(KDRow *x, id b) { return [x.title.lowercaseString containsString:self->_q] || [x.detail.lowercaseString containsString:self->_q]; }]]; if (r.count) [f addObject:@[s[0], r]]; } out = f; }
    _impl.sections = out; [self.tableView reloadData];
}
@end

@interface KDDeviceVC () @property KDListVC *impl; @end
@implementation KDDeviceVC { NSArray *_pk, *_th, *_pr, *_cr; }
- (instancetype)init { return [super initWithStyle:UITableViewStyleInsetGrouped]; }
- (void)viewDidLoad { [super viewDidLoad]; self.title = @"Device"; KDStyleTable(self.tableView); _impl = [KDListVC new]; self.tableView.dataSource = _impl; self.tableView.delegate = _impl; self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(load)]; }
- (void)viewWillAppear:(BOOL)a { [super viewWillAppear:a]; [self load]; }
- (void)push:(NSString *)t text:(NSString *)s { [self.navigationController pushViewController:[[KDEditorVC alloc] initWithTitle:t text:KDStr(s, KDText())] animated:YES]; }
- (void)load {
    [self draw]; __weak typeof(self) w = self;
    KDRun(@"dpkg-query -W -f='${Package}\\t${Version}\\t${Section}\\n' | grep -v -e '^gsc' -e '^cy+' | sort", nil, nil, ^(int s, NSString *o) { typeof(self) x = w; if (!x) return; NSArray *l = [[o stringByTrimmingCharactersInSet:NSCharacterSet.newlineCharacterSet] componentsSeparatedByString:@"\n"]; x->_pk = @[row([NSString stringWithFormat:@"%lu installed packages", (unsigned long)l.count], @"Tap to see them all", nil, ^{ [w push:@"Packages" text:[o stringByReplacingOccurrencesOfString:@"\t" withString:@"  "]]; }), row(@"Check for updates", @"apt list --upgradable (uses the last downloaded lists)", nil, ^{ [KDRoot.shared terminal:@"apt list --upgradable" cwd:KD_HOME]; })]; [x draw]; });
    KDRun(@"setopt nullglob; grep -l 'makefiles/common.mk' /dev/null ~/*/Makefile ~/*/*/Makefile /var/mobile/Documents/*/Makefile 2>/dev/null | grep -v '^/var/jb/var/mobile/theos/'", nil, nil, ^(int s, NSString *o) { typeof(self) x = w; if (!x) return; NSMutableArray *a = [NSMutableArray array]; for (NSString *f in [o componentsSeparatedByString:@"\n"]) if ([f hasPrefix:@"/"] ) { NSString *d = f.stringByDeletingLastPathComponent; [a addObject:row(d.lastPathComponent, KDShortPath(d), nil, ^{ [w project:d]; })]; } x->_th = a.count ? a : @[row(@"No Theos projects found", @"Looked in ~ and /var/mobile/Documents", KDDim(), nil)]; [x draw]; });
    KDRun(@"ps axo rss,pid,comm -m | sed 1d | sort -rn | head -12", nil, nil, ^(int s, NSString *o) { typeof(self) x = w; if (!x) return; NSMutableArray *a = [NSMutableArray array]; for (NSString *l in [o componentsSeparatedByString:@"\n"]) { NSScanner *z = [NSScanner scannerWithString:l]; int kb, pid; if (![z scanInt:&kb] || ![z scanInt:&pid]) continue; NSString *n = [[l substringFromIndex:z.scanLocation] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet]; [a addObject:row([NSString stringWithFormat:@"%5.0f MB  %@", kb / 1024., n.lastPathComponent], [NSString stringWithFormat:@"pid %d", pid], nil, nil)]; } x->_pr = a.count ? a : @[row(@"Not available", nil, KDDim(), nil)]; [x draw]; });
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *d = @"/var/mobile/Library/Logs/CrashReporter"; NSFileManager *fm = NSFileManager.defaultManager; NSMutableArray *f = [NSMutableArray array]; for (NSString *n in [fm contentsOfDirectoryAtPath:d error:nil]) if ([n.pathExtension isEqual:@"ips"]) { NSString *p = [d stringByAppendingPathComponent:n]; NSDate *m = [fm attributesOfItemAtPath:p error:nil].fileModificationDate; if (m) [f addObject:@[p, m]]; } [f sortUsingComparator:^NSComparisonResult(NSArray *a, NSArray *b) { return [b[1] compare:a[1]]; }];
        dispatch_async(dispatch_get_main_queue(), ^{ typeof(self) x = w; if (!x) return; NSMutableArray *a = [NSMutableArray array]; for (NSArray *c in [f subarrayWithRange:NSMakeRange(0, MIN(20, f.count))]) { NSString *p = c[0]; [a addObject:row(p.lastPathComponent, [NSDateFormatter localizedStringFromDate:c[1] dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterShortStyle], nil, ^{ [w crash:p]; })]; } x->_cr = a.count ? a : @[row(@"No crash logs", nil, KDDim(), nil)]; [x draw]; }); });
}
- (void)crash:(NSString *)p { __weak typeof(self) w = self; UIAlertController *a = [UIAlertController alertControllerWithTitle:p.lastPathComponent message:nil preferredStyle:UIAlertControllerStyleAlert]; [a addAction:[UIAlertAction actionWithTitle:@"View" style:0 handler:^(UIAlertAction *x) { [w.navigationController pushViewController:[[KDEditorVC alloc] initWithPath:p] animated:YES]; }]]; [a addAction:[UIAlertAction actionWithTitle:@"Ask Claude about it" style:0 handler:^(UIAlertAction *x) { [KDRoot.shared show:@"chat"]; [KDRoot.shared.chat insert:[NSString stringWithFormat:@"Explain this crash log and the likely cause: @%@", p]]; }]]; [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]]; [self presentViewController:a animated:YES completion:nil]; }
- (void)project:(NSString *)d { UIAlertController *a = [UIAlertController alertControllerWithTitle:d.lastPathComponent message:KDShortPath(d) preferredStyle:UIAlertControllerStyleAlert]; for (NSArray *x in @[@[@"Build package", @"make package"], @[@"Clean", @"make clean"]]) [a addAction:[UIAlertAction actionWithTitle:x[0] style:0 handler:^(UIAlertAction *z) { [KDRoot.shared terminal:x[1] cwd:d]; }]]; [a addAction:[UIAlertAction actionWithTitle:@"Start Claude here" style:0 handler:^(UIAlertAction *z) { [KDRoot.shared newChat:d]; }]]; [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]]; [self presentViewController:a animated:YES completion:nil]; }
- (void)draw {
    struct statfs f; statfs("/private/var", &f); double tot = (double)f.f_blocks * f.f_bsize, fr = (double)f.f_bavail * f.f_bsize; vm_statistics64_data_t v; mach_msg_type_number_t n = HOST_VM_INFO64_COUNT; host_statistics64(mach_host_self(), HOST_VM_INFO64, (host_info64_t)&v, &n); double mem = NSProcessInfo.processInfo.physicalMemory, av = (double)(v.free_count + v.inactive_count + v.purgeable_count) * vm_kernel_page_size;
    UIDevice *D = UIDevice.currentDevice; D.batteryMonitoringEnabled = YES; struct timeval bt; size_t z = sizeof bt; sysctlbyname("kern.boottime", &bt, &z, NULL, 0); double up = NSDate.date.timeIntervalSince1970 - bt.tv_sec; char hw[64] = ""; z = sizeof hw; sysctlbyname("hw.machine", hw, &z, NULL, 0); NSArray *wait = @[row(@"Loading…", nil, KDDim(), nil)];
    _impl.sections = @[@[@"SYSTEM", @[row([NSString stringWithFormat:@"%s · iPadOS %@", hw, D.systemVersion], [NSString stringWithFormat:@"Up %.0f h %.0f min", floor(up / 3600), floor(fmod(up, 3600) / 60)], nil, nil), row([NSString stringWithFormat:@"%@ storage", KDBar(1 - fr / tot, 20)], [NSString stringWithFormat:@"%.1f GB free of %.0f GB", fr / 1e9, tot / 1e9], fr < 3e9 ? KDYellow() : KDBlue(), nil), row([NSString stringWithFormat:@"%@ memory", KDBar(1 - av / mem, 20)], [NSString stringWithFormat:@"about %.1f GB available of %.1f GB", av / 1e9, mem / 1e9], KDBlue(), nil), row([NSString stringWithFormat:@"%@ battery", KDBar(D.batteryLevel, 20)], [NSString stringWithFormat:@"%.0f%%%@", D.batteryLevel * 100, D.batteryState == UIDeviceBatteryStateCharging ? @", charging" : @""], KDBlue(), nil)]],
        @[@"THEOS PROJECTS", _th ?: wait], @[@"PACKAGES", _pk ?: wait], @[@"CRASH LOGS", _cr ?: wait], @[@"BIGGEST PROCESSES", _pr ?: wait]]; [self.tableView reloadData];
}
@end
