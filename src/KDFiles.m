#import "KDPanels.h"
#import "KDTheme.h"
#import "KDRoot.h"
#import "KDChatVC.h"
#import "KDProcess.h"
#import "KDTranscript.h"
@implementation KDEditorVC { NSString *_path; UITextView *_tv; NSStringEncoding _enc; NSAttributedString *_static; NSDate *_date; BOOL _dirty; }
- (instancetype)initWithPath:(NSString *)p { if ((self = [super init])) { _path = p; self.title = p.lastPathComponent; } return self; }
- (instancetype)initWithTitle:(NSString *)t text:(NSAttributedString *)s { if ((self = [super init])) { self.title = t; _static = s; } return self; }
- (NSDate *)mtime { return [NSFileManager.defaultManager attributesOfItemAtPath:_path error:nil].fileModificationDate; }
- (void)viewDidLoad {
    [super viewDidLoad]; self.view.backgroundColor = KDBg(); __weak typeof(self) w = self;
    UIImage *img = _path && [@[@"png", @"jpg", @"jpeg", @"gif", @"heic", @"webp"] containsObject:_path.pathExtension.lowercaseString] ? [UIImage imageWithContentsOfFile:_path] : nil; UIBarButtonItem *at = [[UIBarButtonItem alloc] initWithTitle:@"@ Mention" style:UIBarButtonItemStylePlain target:self action:@selector(mention)];
    if (img) { UIImageView *v = [[UIImageView alloc] initWithImage:img]; v.contentMode = UIViewContentModeScaleAspectFit; v.frame = self.view.bounds; v.autoresizingMask = 18; [self.view addSubview:v]; self.navigationItem.rightBarButtonItem = at; return; }
    _tv = [[UITextView alloc] initWithFrame:self.view.bounds]; _tv.autoresizingMask = 18; _tv.backgroundColor = KDBg(); _tv.tintColor = KDOrange(); _tv.textContainerInset = UIEdgeInsetsMake(14, 12, 14, 12); _tv.alwaysBounceVertical = YES; _tv.keyboardAppearance = UIKeyboardAppearanceDark; _tv.autocorrectionType = UITextAutocorrectionTypeNo; _tv.autocapitalizationType = UITextAutocapitalizationTypeNone; _tv.smartQuotesType = UITextSmartQuotesTypeNo; _tv.smartDashesType = UITextSmartDashesTypeNo; [self.view addSubview:_tv];
    [NSNotificationCenter.defaultCenter addObserverForName:UIKeyboardWillChangeFrameNotification object:nil queue:nil usingBlock:^(NSNotification *n) { typeof(self) s = w; if (!s) return; CGRect f = [s.view convertRect:[n.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue] fromView:nil]; UIEdgeInsets i = UIEdgeInsetsMake(0, 0, MAX(0, CGRectGetMaxY(s.view.bounds) - f.origin.y), 0); s->_tv.contentInset = i; }];
    if (_static) { _tv.editable = NO; _tv.attributedText = _static; return; }
    unsigned long long size = [NSFileManager.defaultManager attributesOfItemAtPath:_path error:nil].fileSize; NSError *e; NSString *t = nil;
    if (size < 1 << 20) t = [NSString stringWithContentsOfFile:_path usedEncoding:&_enc error:&e] ?: [NSString stringWithContentsOfFile:_path encoding:(_enc = NSUTF8StringEncoding) error:&e];
    _tv.font = KDMono(KDFontSize, NO); _tv.textColor = KDText();
    if (!t) { _tv.editable = NO; _tv.textColor = KDDim(); _tv.text = size >= 1 << 20 ? [NSString stringWithFormat:@"Too large to edit here (%.1f MB). Ask Claude or use the terminal.", size / 1e6] : [NSString stringWithFormat:@"Can't show this file as text.\n%@", e.localizedDescription ?: @""]; self.navigationItem.rightBarButtonItem = at; return; }
    _tv.text = t; _date = [self mtime]; _tv.editable = [NSFileManager.defaultManager isWritableFileAtPath:_path];
    self.navigationItem.rightBarButtonItems = _tv.editable ? @[[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemSave target:self action:@selector(save)], at] : @[at];
}
- (void)viewDidLayoutSubviews { [super viewDidLayoutSubviews]; [self toLine]; }
- (void)viewDidAppear:(BOOL)a { [super viewDidAppear:a]; [self.view layoutIfNeeded]; [self toLine]; _line = 0; }   // from now on the user scrolls
- (void)toLine {   // the line a link was about
    if (_line < 1 || !_tv.text.length || !_tv.bounds.size.width) return; NSInteger n = _line; NSString *t = _tv.text; NSRange r = NSMakeRange(0, 0); for (NSUInteger at = 0; n && at < t.length; n--) { r = [t lineRangeForRange:NSMakeRange(at, 0)]; at = NSMaxRange(r); } if (n) return;
    _tv.layoutManager.allowsNonContiguousLayout = NO; [_tv.layoutManager ensureLayoutForTextContainer:_tv.textContainer]; [_tv layoutIfNeeded]; CGRect b = [_tv.layoutManager boundingRectForGlyphRange:[_tv.layoutManager glyphRangeForCharacterRange:r actualCharacterRange:NULL] inTextContainer:_tv.textContainer]; [_tv.textStorage addAttribute:NSBackgroundColorAttributeName value:KDSel() range:r];
    CGFloat top = -_tv.adjustedContentInset.top, end = MAX(top, [_tv.layoutManager usedRectForTextContainer:_tv.textContainer].size.height + _tv.textContainerInset.top + _tv.textContainerInset.bottom + _tv.adjustedContentInset.bottom - _tv.bounds.size.height); _tv.contentOffset = CGPointMake(0, MIN(end, MAX(top, CGRectGetMidY(b) - _tv.bounds.size.height / 3)));
}
- (void)mention { [KDRoot.shared show:@"chat"]; [KDRoot.shared.chat attachPath:_path]; }
- (void)save {
    __weak typeof(self) w = self; void (^go)(void) = ^{ typeof(self) s = w; NSError *e; NSFileManager *fm = NSFileManager.defaultManager; NSString *real = s->_path.stringByResolvingSymlinksInPath; NSNumber *perm = [fm attributesOfItemAtPath:real error:nil][NSFilePosixPermissions];
        if (![s->_tv.text writeToFile:real atomically:YES encoding:s->_enc error:&e]) { KDAlert(s, @"Not saved", e.localizedDescription); return; } if (perm) [fm setAttributes:@{NSFilePosixPermissions: perm} ofItemAtPath:real error:nil]; s->_date = [s mtime]; [s->_tv resignFirstResponder]; s.navigationItem.prompt = @"✔︎ Saved"; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1500 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ w.navigationItem.prompt = nil; }); };
    if ([_path.pathExtension isEqual:@"json"] && ![NSJSONSerialization JSONObjectWithData:[_tv.text dataUsingEncoding:4] options:NSJSONReadingFragmentsAllowed error:nil]) { KDConfirm(self, @"This isn't valid JSON", @"Claude Code may ignore the file or refuse to start with it.", @"Save anyway", go); return; }
    if (_date && ![[self mtime] isEqual:_date]) KDConfirm(self, @"File changed on disk", @"Something else, perhaps Claude, changed this file since you opened it. Saving overwrites those changes.", @"Overwrite", go); else go();
}
@end

@implementation KDFilesVC { NSString *_path; NSArray<NSURL *> *_items; NSMutableDictionary *_dirs; BOOL _hidden, _found; }
- (instancetype)initWithPath:(NSString *)p { if ((self = [super initWithStyle:UITableViewStylePlain])) { _path = p; self.title = KDShortPath(p); _hidden = [NSUserDefaults.standardUserDefaults boolForKey:@"hidden"]; } return self; }
- (void)viewDidLoad {
    [super viewDidLoad]; KDStyleTable(self.tableView); self.refreshControl = [UIRefreshControl new]; [self.refreshControl addTarget:self action:@selector(load) forControlEvents:UIControlEventValueChanged]; __weak typeof(self) w = self;
    UIAction *(^a)(NSString *, NSString *, void (^)(void)) = ^(NSString *t, NSString *i, void (^b)(void)) { return [UIAction actionWithTitle:t image:[UIImage systemImageNamed:i] identifier:nil handler:^(UIAction *x) { b(); }]; };
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"ellipsis.circle"] menu:[UIMenu menuWithTitle:@"" children:@[
        a(@"Start Claude here", @"sparkle", ^{ typeof(self) s = w; if (s) [KDRoot.shared newChat:s->_path]; }), a(@"Terminal here", @"terminal", ^{ typeof(self) s = w; if (s) [KDRoot.shared terminal:nil cwd:s->_path]; }),
        a(@"New file", @"doc.badge.plus", ^{ [w make:NO]; }), a(@"New folder", @"folder.badge.plus", ^{ [w make:YES]; }),
        a(@"Go to…", @"arrow.right", ^{ typeof(self) s = w; if (!s) return; KDAsk(s, @"Go to folder", nil, s->_path, ^(NSString *t) { BOOL d; if ([t hasPrefix:@"~"]) t = [KD_HOME stringByAppendingString:[t substringFromIndex:1]]; if ([NSFileManager.defaultManager fileExistsAtPath:t isDirectory:&d] && d) [w.navigationController pushViewController:[[KDFilesVC alloc] initWithPath:t] animated:YES]; else KDAlert(w, @"No such folder", t); }); }),
        a(@"Show or hide hidden files", @"eye", ^{ typeof(self) s = w; if (!s) return; s->_hidden = !s->_hidden; [NSUserDefaults.standardUserDefaults setBool:s->_hidden forKey:@"hidden"]; [s load]; })]]];
}
- (void)viewWillAppear:(BOOL)a { [super viewWillAppear:a]; [self load]; }
- (void)viewDidAppear:(BOOL)a { [super viewDidAppear:a]; if (!_mark || _found) return; _found = YES; for (NSUInteger i = 0; i < _items.count; i++) if ([_items[i].lastPathComponent isEqual:_mark]) [self.tableView scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:i + 1 inSection:0] atScrollPosition:UITableViewScrollPositionMiddle animated:NO]; }
- (void)load {
    NSError *e; NSArray *c = [NSFileManager.defaultManager contentsOfDirectoryAtURL:[NSURL fileURLWithPath:_path] includingPropertiesForKeys:@[NSURLIsDirectoryKey, NSURLFileSizeKey, NSURLContentModificationDateKey] options:_hidden ? 0 : NSDirectoryEnumerationSkipsHiddenFiles error:&e]; _dirs = [NSMutableDictionary dictionary];
    for (NSURL *u in c) { BOOL d = NO; [NSFileManager.defaultManager fileExistsAtPath:u.path isDirectory:&d]; _dirs[u.path] = @(d); } NSDictionary *D = _dirs;
    _items = [c sortedArrayUsingComparator:^NSComparisonResult(NSURL *x, NSURL *y) { BOOL a = [D[x.path] boolValue], b = [D[y.path] boolValue]; return a != b ? (a ? NSOrderedAscending : NSOrderedDescending) : [x.lastPathComponent localizedStandardCompare:y.lastPathComponent]; }];
    [self.refreshControl endRefreshing]; [self.tableView reloadData]; UILabel *l = nil; if (!c.count) { l = [UILabel new]; l.numberOfLines = 0; l.textAlignment = NSTextAlignmentCenter; l.font = KDMono(14, NO); l.textColor = KDDim(); l.text = e ? e.localizedDescription : @"Empty folder"; } self.tableView.backgroundView = l;
}
- (void)make:(BOOL)dir { __weak typeof(self) w = self; KDAsk(self, dir ? @"New folder" : @"New file", nil, @"", ^(NSString *t) { typeof(self) s = w; if (!t.length || !s) return; NSString *p = [s->_path stringByAppendingPathComponent:t]; NSFileManager *fm = NSFileManager.defaultManager; NSError *e; if ([fm fileExistsAtPath:p]) { KDAlert(s, @"That name is already used", nil); return; } BOOL ok = dir ? [fm createDirectoryAtPath:p withIntermediateDirectories:NO attributes:nil error:&e] : [NSData.data writeToFile:p options:NSDataWritingWithoutOverwriting error:&e]; if (!ok) KDAlert(s, @"Couldn't create it", e.localizedDescription); [s load]; }); }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 1; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return _items.count + 1; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"f"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"f"]; c.backgroundColor = KDBg(); c.textLabel.font = KDMono(15, NO); c.detailTextLabel.font = KDMono(12, NO); c.detailTextLabel.textColor = KDDim(); c.textLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    if (!p.row) { c.textLabel.text = @"../"; c.textLabel.textColor = KDDim(); c.detailTextLabel.text = nil; return c; } NSURL *u = _items[p.row - 1]; if ([u.lastPathComponent isEqual:_mark]) c.backgroundColor = KDSel(); BOOL d = [_dirs[u.path] boolValue]; c.textLabel.text = d ? [u.lastPathComponent stringByAppendingString:@"/"] : u.lastPathComponent; c.textLabel.textColor = d ? KDOrange() : KDText();
    NSNumber *z; [u getResourceValue:&z forKey:NSURLFileSizeKey error:nil]; c.detailTextLabel.text = d ? nil : [NSByteCountFormatter stringFromByteCount:z.longLongValue countStyle:NSByteCountFormatterCountStyleFile]; return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p { [t deselectRowAtIndexPath:p animated:YES]; NSString *x = p.row ? _items[p.row - 1].path : _path.stringByDeletingLastPathComponent; [self.navigationController pushViewController:!p.row || [_dirs[x] boolValue] ? [[KDFilesVC alloc] initWithPath:x] : [[KDEditorVC alloc] initWithPath:x] animated:YES]; }
- (UIContextMenuConfiguration *)tableView:(UITableView *)t contextMenuConfigurationForRowAtIndexPath:(NSIndexPath *)p point:(CGPoint)pt {
    if (!p.row) return nil; NSString *x = _items[p.row - 1].path; BOOL d = [_dirs[x] boolValue]; __weak typeof(self) w = self; NSFileManager *fm = NSFileManager.defaultManager;
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray *s) {
        NSMutableArray *a = [NSMutableArray array]; if (d) [a addObject:[UIAction actionWithTitle:@"Start Claude here" image:nil identifier:nil handler:^(UIAction *z) { [KDRoot.shared newChat:x]; }]];
        [a addObject:[UIAction actionWithTitle:@"Mention in chat" image:nil identifier:nil handler:^(UIAction *z) { [KDRoot.shared show:@"chat"]; [KDRoot.shared.chat attachPath:x]; }]]; [a addObject:[UIAction actionWithTitle:@"Copy path" image:nil identifier:nil handler:^(UIAction *z) { UIPasteboard.generalPasteboard.string = x; }]];
        [a addObject:[UIAction actionWithTitle:@"Rename" image:nil identifier:nil handler:^(UIAction *z) { KDAsk(w, @"Rename", nil, x.lastPathComponent, ^(NSString *n) { NSError *e; if (n.length && ![n isEqual:x.lastPathComponent] && ![fm moveItemAtPath:x toPath:[x.stringByDeletingLastPathComponent stringByAppendingPathComponent:n] error:&e]) KDAlert(w, @"Couldn't rename", e.localizedDescription); [w load]; }); }]];
        UIAction *del = [UIAction actionWithTitle:@"Delete" image:nil identifier:nil handler:^(UIAction *z) { KDConfirm(w, [NSString stringWithFormat:@"Delete “%@”?", x.lastPathComponent], d ? @"This deletes the folder and everything in it. It can't be undone." : @"This can't be undone.", @"Delete", ^{ NSError *e; if (![fm removeItemAtPath:x error:&e]) KDAlert(w, @"Couldn't delete", e.localizedDescription); [w load]; }); }]; del.attributes = UIMenuElementAttributesDestructive; [a addObject:del]; return [UIMenu menuWithTitle:@"" children:a]; }];
}
@end

@implementation KDChangesVC { NSArray<KDItem *> *_c; NSString *_git; }
- (void)viewDidLoad { [super viewDidLoad]; KDStyleTable(self.tableView); self.title = @"Changes"; self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(load)]; }
- (void)viewWillAppear:(BOOL)a { [super viewWillAppear:a]; [self load]; }
- (void)load {
    KDChatVC *c = KDRoot.shared.chat; _c = c.transcript.changes.reverseObjectEnumerator.allObjects; _git = nil; [self.tableView reloadData]; __weak typeof(self) w = self;
    KDRun(@"git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 9; git status --short --branch; echo; git diff HEAD --no-color 2>/dev/null || git diff --no-color", c.session.cwd ?: KD_HOME, nil, ^(int s, NSString *o) { typeof(self) x = w; if (!x) return; x->_git = s == 9 ? @"" : o; [x.tableView reloadData]; });
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 2; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return s ? @"Edits in this conversation" : @"Git"; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return s ? MAX(1, _c.count) : 1; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"x"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"x"]; c.backgroundColor = KDBg(); c.textLabel.numberOfLines = 0; c.selectionStyle = UITableViewCellSelectionStyleNone;
    if (!p.section) { c.textLabel.attributedText = KDStr(!_git ? @"Checking…" : _git.length ? [NSString stringWithFormat:@"%@\n(tap for the full diff)", [_git componentsSeparatedByString:@"\n\n"].firstObject] : @"This folder isn't a git repository.", KDDim()); return c; }
    c.textLabel.attributedText = _c.count ? [_c[p.row] render] : KDStr(@"Claude hasn't edited any files in this conversation.", KDDim()); return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    if (p.section) { if (!_c.count) return; KDItem *i = _c[p.row]; NSMutableAttributedString *s = [KDStr([KDShortPath(i.input[@"file_path"]) stringByAppendingString:@"\n\n"], KDOrange()) mutableCopy]; [s appendAttributedString:KDDiff(i.patch, 5000)]; [self.navigationController pushViewController:[[KDEditorVC alloc] initWithTitle:[i.input[@"file_path"] lastPathComponent] ?: @"Change" text:s] animated:YES]; return; }
    if (!_git.length) return; NSMutableAttributedString *o = [NSMutableAttributedString new]; NSString *g = _git.length > 200000 ? [_git substringToIndex:[_git rangeOfComposedCharacterSequenceAtIndex:200000].location] : _git;
    for (NSString *l in [g componentsSeparatedByString:@"\n"]) { BOOL a = [l hasPrefix:@"+"] && ![l hasPrefix:@"+++"], d = [l hasPrefix:@"-"] && ![l hasPrefix:@"---"]; NSMutableAttributedString *s = [KDStr([l stringByAppendingString:@"\n"], a || d ? KDText() : [l hasPrefix:@"@@"] ? KDBlue() : [l hasPrefix:@"diff "] ? KDOrange() : KDDim()) mutableCopy]; if (a || d) [s addAttribute:NSBackgroundColorAttributeName value:KDHex(a ? 0x1F4D2B : 0x5C2230) range:NSMakeRange(0, s.length - 1)]; [o appendAttributedString:s]; }
    [self.navigationController pushViewController:[[KDEditorVC alloc] initWithTitle:@"git diff" text:o] animated:YES];
}
@end
