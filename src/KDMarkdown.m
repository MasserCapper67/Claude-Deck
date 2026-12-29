#import "KDMarkdown.h"
#import "KDTheme.h"
static NSAttributedString *markdown(NSString *md, UIColor *c, NSString *dir);
static NSDictionary *attrs(UIColor *c, BOOL bold, BOOL italic) {
    NSMutableDictionary *d = [@{NSFontAttributeName: KDMono(KDFontSize, bold), NSForegroundColorAttributeName: c} mutableCopy];
    if (italic) d[NSObliquenessAttributeName] = @0.15;
    return d;
}
NSString *KDFileAt(NSString *t, NSString *dir, NSInteger *line) {
    if (line) *line = 0; if (!t.length || t.length > 1000 || !dir) return nil; t = [t stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet]; NSFileManager *fm = NSFileManager.defaultManager;
    if ([t hasPrefix:@"file://"]) t = [NSURL URLWithString:t].path ?: @""; else if ([t hasPrefix:@"$HOME/"]) t = [@"~" stringByAppendingString:[t substringFromIndex:5]];
    BOOL full = [t hasPrefix:@"/"] || [t hasPrefix:@"~/"]; if (!full && (![t containsString:@"/"] && ![t containsString:@"."])) return nil; if (![[t stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"./~"]] length]) return nil;
    NSString *(^at)(NSString *) = ^NSString *(NSString *x) { x = ([x hasPrefix:@"~/"] ? [KD_HOME stringByAppendingString:[x substringFromIndex:1]] : full ? x : [dir stringByAppendingPathComponent:x]).stringByStandardizingPath; return [fm fileExistsAtPath:x] ? x : nil; };
    NSString *f = at(t); if (f) return f;
    static NSRegularExpression *re; static dispatch_once_t once; dispatch_once(&once, ^{ re = [NSRegularExpression regularExpressionWithPattern:@"^(.+?):(\\d+)(?:[-:]\\d+)?$" options:0 error:nil]; });
    NSTextCheckingResult *m = [re firstMatchInString:t options:0 range:NSMakeRange(0, t.length)]; if (m && (f = at([t substringWithRange:[m rangeAtIndex:1]]))) { if (line) *line = [t substringWithRange:[m rangeAtIndex:2]].integerValue; return f; }
    NSString *u = t.stringByRemovingPercentEncoding; return u && ![u isEqual:t] ? at(u) : nil;
}
// the attributes that make text open a file; nil if there is no such file
static NSDictionary *opens(NSString *t, NSString *dir, NSDictionary *a) {
    NSInteger n; NSString *f = KDFileAt(t, dir, &n); if (!f) return nil; NSMutableDictionary *d = [a mutableCopy]; d[NSForegroundColorAttributeName] = KDBlue(); d[NSUnderlineStyleAttributeName] = @1; d[KDActKey] = @"file"; d[KDPathKey] = n ? [NSString stringWithFormat:@"%@:%ld", f, (long)n] : f; return d;
}
// inline: `code`, **bold**, *italic*, [text](address), bare addresses and paths. With `dir`, files that exist can be tapped.
static NSAttributedString *inl(NSString *s, UIColor *c, BOOL bold, NSString *dir) {
    static NSRegularExpression *re; static dispatch_once_t once;
    dispatch_once(&once, ^{ re = [NSRegularExpression regularExpressionWithPattern:@"`([^`\\n]+)`|\\*\\*(.+?)\\*\\*|(?<![\\*\\w])\\*([^\\*\\s][^\\*\\n]*?)\\*(?!\\w)|\\[([^\\]\\n]+)\\]\\((?:<([^>\\n]+)>|([^)\\n]+))\\)|(https?://[^\\s<>\\)`]+)|(?<![\\w/.~$:\\\\-])((?:~|\\$HOME)?/[^\\s<>\\(\\)`'\"\\*|]+)" options:0 error:nil]; });
    NSMutableAttributedString *o = [NSMutableAttributedString new]; __block NSUInteger pos = 0;
    void (^add)(NSString *, NSDictionary *) = ^(NSString *t, NSDictionary *a) { [o appendAttributedString:[[NSAttributedString alloc] initWithString:t attributes:a]]; };
    [re enumerateMatchesInString:s options:0 range:NSMakeRange(0, s.length) usingBlock:^(NSTextCheckingResult *m, NSMatchingFlags f, BOOL *stop) {
        add([s substringWithRange:NSMakeRange(pos, m.range.location - pos)], attrs(c, bold, NO));
        NSString *(^g)(int) = ^NSString *(int i) { NSRange r = [m rangeAtIndex:i]; return r.location == NSNotFound ? nil : [s substringWithRange:r]; };
        if (g(1)) add(g(1), opens(g(1), dir, attrs(c, bold, NO)) ?: attrs(KDBlue(), bold, NO));
        else if (g(2)) [o appendAttributedString:inl(g(2), c, YES, dir)];
        else if (g(3)) add(g(3), attrs(c, bold, YES));
        else if (g(8)) {   // a path without backticks: the full stop after it is not part of it
            NSString *t = g(8), *e = @""; NSDictionary *a = opens(t, dir, attrs(c, bold, NO)); while (!a && t.length > 1 && [@".,;:!?]}" containsString:[t substringFromIndex:t.length - 1]]) { e = [[t substringFromIndex:t.length - 1] stringByAppendingString:e]; t = [t substringToIndex:t.length - 1]; a = opens(t, dir, attrs(c, bold, NO)); }
            if (a) { add(t, a); add(e, attrs(c, bold, NO)); } else add(g(8), attrs(c, bold, NO));
        } else {
            NSString *to = g(5) ?: g(6) ?: g(7); NSMutableDictionary *a = [attrs(KDBlue(), bold, NO) mutableCopy]; NSURL *u = [NSURL URLWithString:[to componentsSeparatedByString:@" \""].firstObject];
            if (u && [@[@"http", @"https"] containsObject:u.scheme ?: @""]) a[NSLinkAttributeName] = u;
            NSDictionary *file = a[NSLinkAttributeName] ? nil : opens(to, dir, a); if (!file && !a[NSLinkAttributeName] && [to containsString:@" "]) { add([s substringWithRange:m.range], attrs(c, bold, NO)); pos = NSMaxRange(m.range); return; }   // brackets, but not a link
            NSString *t = g(4) ?: g(7); if (g(4).length > 2 && [t hasPrefix:@"`"] && [t hasSuffix:@"`"]) t = [t substringWithRange:NSMakeRange(1, t.length - 2)]; add(t, file ?: a);
        }
        pos = NSMaxRange(m.range);
    }];
    add([s substringFromIndex:pos], attrs(c, bold, NO)); return o;
}
static NSArray<NSString *> *cells(NSString *l) {
    l = [l stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    if ([l hasPrefix:@"|"]) l = [l substringFromIndex:1]; if ([l hasSuffix:@"|"]) l = [l substringToIndex:l.length - 1];
    NSMutableArray *a = [NSMutableArray array];
    for (NSString *x in [l componentsSeparatedByString:@"|"]) [a addObject:[x stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet]];
    return a;
}
static NSAttributedString *table(NSArray<NSString *> *lines, UIColor *c, NSString *dir) {
    NSMutableArray<NSArray *> *rows = [NSMutableArray array]; NSUInteger cols = 0;
    for (NSUInteger i = 0; i < lines.count; i++) if (i != 1) {
        NSMutableArray *r = [NSMutableArray array]; for (NSString *x in cells(lines[i])) [r addObject:inl(x, i ? c : KDOrange(), i == 0, dir)];
        [rows addObject:r]; cols = MAX(cols, r.count);
    }
    NSMutableData *wd = [NSMutableData dataWithLength:(cols + 1) * sizeof(NSUInteger)]; NSUInteger *w = wd.mutableBytes; NSUInteger total = 0;
    for (NSArray *r in rows) for (NSUInteger i = 0; i < r.count; i++) w[i] = MAX(w[i], [r[i] length]);
    for (NSUInteger i = 0; i < cols; i++) total += w[i] + 3;
    NSMutableAttributedString *o = [NSMutableAttributedString new];
    BOOL wide = total > 84; // too wide for columns: one "header: value" block per row
    [rows enumerateObjectsUsingBlock:^(NSArray *r, NSUInteger ri, BOOL *stop) {
        if (wide && ri == 0) return;
        for (NSUInteger i = 0; i < r.count; i++) {
            if (wide) {
                [o appendAttributedString:KDStr(i ? @"  " : @"▪ ", KDOrange())];
                if (i < rows[0].count && [rows[0][i] length]) { [o appendAttributedString:KDStr([[rows[0][i] string] stringByAppendingString:@": "], KDDim())]; }
                [o appendAttributedString:r[i]]; [o appendAttributedString:KDStr(@"\n", c)];
            } else {
                [o appendAttributedString:r[i]]; [o appendAttributedString:KDStr([@"" stringByPaddingToLength:w[i] - [r[i] length] withString:@" " startingAtIndex:0], c)];
                if (i + 1 < r.count) [o appendAttributedString:KDStr(@" │ ", KDLine())];
            }
        }
        if (!wide) {
            [o appendAttributedString:KDStr(@"\n", c)];
            if (ri == 0) [o appendAttributedString:KDStr([[@"" stringByPaddingToLength:total > 3 ? total - 3 : 1 withString:@"─" startingAtIndex:0] stringByAppendingString:@"\n"], KDLine())];
        }
    }];
    (void)wd.length; return o;
}
NSAttributedString *KDMarkdown(NSString *md, UIColor *c) { return markdown(md, c, nil); }
NSAttributedString *KDMarkdownActions(NSString *md, UIColor *c, NSString *dir) { return markdown(md, c, dir ?: KD_HOME); }
NSString *KDPlain(NSAttributedString *s) {
    NSMutableString *o = [NSMutableString string]; [s enumerateAttribute:KDCodeKey inRange:NSMakeRange(0, s.length) options:0 usingBlock:^(id v, NSRange r, BOOL *stop) { if (!v) [o appendString:[s.string substringWithRange:r]]; }]; return o;
}
static NSAttributedString *buttons(NSArray<NSString *> *lines, NSString *lang, NSString *dir) {
    BOOL prompt = NO, all = YES; for (NSString *l in lines) if (l.length) { if ([l hasPrefix:@"$ "]) prompt = YES; else all = NO; } NSMutableArray *a = [NSMutableArray array]; for (NSString *l in lines) [a addObject:prompt && all && l.length ? [l substringFromIndex:2] : l];
    NSString *code = [a componentsJoinedByString:@"\n"]; if (![code stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length) return [NSAttributedString new];
    BOOL shell = !lang.length || [@[@"sh", @"bash", @"zsh", @"shell", @"console", @"terminal", @"shellsession"] containsObject:lang]; NSMutableAttributedString *o = [NSMutableAttributedString new];
    NSMutableArray<NSString *> *files = [NSMutableArray array]; BOOL runs = NO, only = YES; for (NSString *l in a) if ([l stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet].length) { NSString *x = KDFileAt(l, dir, NULL); BOOL d = NO; if (x) { [files addObject:x]; [NSFileManager.defaultManager fileExistsAtPath:x isDirectory:&d]; if (!d && [NSFileManager.defaultManager isExecutableFileAtPath:x]) runs = YES; } else only = NO; }
    if (!only || files.count > 6) [files removeAllObjects]; else if (!runs) shell = NO;   // nothing but files: show them. A program can also be meant as a command
    UIFont *f = KDMono(KDFontSize - 1, NO); void (^add)(NSString *, NSString *) = ^(NSString *t, NSString *act) { NSMutableDictionary *d = [@{NSFontAttributeName: f, NSForegroundColorAttributeName: KDOrange()} mutableCopy]; if ([act hasPrefix:@"/"]) { d[KDActKey] = @"file"; d[KDPathKey] = act; } else if (act) d[KDActKey] = act; [o appendAttributedString:[[NSAttributedString alloc] initWithString:t attributes:d]]; };
    add(@"  ", nil); add(@"[ copy ]", @"copy"); if (shell) { add(@"   ", nil); add(@"[ to terminal ]", @"term"); } for (NSString *x in files) { add(files.count > 1 ? @"\n  " : @"   ", nil); add(files.count > 1 ? [NSString stringWithFormat:@"[ show %@ in Files ]", x.lastPathComponent] : @"[ show in Files ]", x); } add(@"\n", nil);
    NSMutableParagraphStyle *p = [NSMutableParagraphStyle new]; p.paragraphSpacingBefore = 5; p.paragraphSpacing = 5; [o addAttributes:@{KDCodeKey: code, NSParagraphStyleAttributeName: p} range:NSMakeRange(0, o.length)]; return o;
}
static NSAttributedString *markdown(NSString *md, UIColor *c, NSString *dir) {   // with a folder: buttons, and links to files
    NSMutableAttributedString *o = [NSMutableAttributedString new]; NSArray<NSString *> *L = [md componentsSeparatedByString:@"\n"];
    NSString *fence = nil, *lang = nil; NSUInteger pad = 0; NSMutableArray<NSString *> *code = nil; static NSRegularExpression *list, *sep; static dispatch_once_t once;
    dispatch_once(&once, ^{
        list = [NSRegularExpression regularExpressionWithPattern:@"^(\\s*)([-*+]|\\d+[.)])\\s+(.*)$" options:0 error:nil];
        sep = [NSRegularExpression regularExpressionWithPattern:@"^\\s*\\|?\\s*:?-+:?\\s*(\\|\\s*:?-+:?\\s*)*\\|?\\s*$" options:0 error:nil];
    });
    for (NSUInteger i = 0; i < L.count; i++) {
        NSString *l = L[i], *t = [l stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet]; NSRange all = NSMakeRange(0, l.length);
        if (fence) {
            if ([t hasPrefix:fence]) { fence = nil; if (dir) [o appendAttributedString:buttons(code, lang, dir)]; continue; }
            NSUInteger cut = 0; while (cut < pad && cut < l.length && [l characterAtIndex:cut] == ' ') cut++; [code addObject:[l substringFromIndex:cut]];
            [o appendAttributedString:[[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"  %@\n", l] attributes:@{NSFontAttributeName: KDMono(KDFontSize - 1, NO), NSForegroundColorAttributeName: KDHex(0xC9E2C4)}]]; continue;
        }
        if ([t hasPrefix:@"```"] || [t hasPrefix:@"~~~"]) {
            fence = [t substringToIndex:3]; code = [NSMutableArray array]; pad = [l rangeOfString:fence].location; lang = [[[t substringFromIndex:3] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet] componentsSeparatedByString:@" "].firstObject.lowercaseString; continue;
        }
        if ([l containsString:@"|"] && i + 1 < L.count && [L[i + 1] containsString:@"-"] && [L[i + 1] containsString:@"|"] && [sep firstMatchInString:L[i + 1] options:0 range:NSMakeRange(0, L[i + 1].length)]) {
            NSUInteger e = i + 2; while (e < L.count && [L[e] containsString:@"|"]) e++;
            [o appendAttributedString:table([L subarrayWithRange:NSMakeRange(i, e - i)], c, dir)]; i = e - 1; continue;
        }
        NSUInteger h = 0; while (h < t.length && h < 6 && [t characterAtIndex:h] == '#') h++;
        if (h && h < t.length && [t characterAtIndex:h] == ' ') { [o appendAttributedString:inl([t substringFromIndex:h + 1], h < 3 ? KDOrange() : c, YES, dir)]; [o appendAttributedString:KDStr(@"\n", c)]; continue; }
        if (t.length >= 3 && ![t stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"-"]].length) { [o appendAttributedString:KDStr(@"────────────────\n", KDLine())]; continue; }
        NSTextCheckingResult *m = [list firstMatchInString:l options:0 range:all];
        if (m) {
            NSString *b = [l substringWithRange:[m rangeAtIndex:2]], *ind = [l substringWithRange:[m rangeAtIndex:1]]; if (b.length == 1) b = @"-";
            NSUInteger st = o.length; [o appendAttributedString:KDStr([NSString stringWithFormat:@"%@%@ ", ind, b], KDOrange())];
            CGFloat cw = [@"0" sizeWithAttributes:@{NSFontAttributeName: KDMono(KDFontSize, NO)}].width;
            NSMutableParagraphStyle *p = [NSMutableParagraphStyle new]; p.headIndent = cw * (ind.length + b.length + 1);
            [o appendAttributedString:inl([l substringWithRange:[m rangeAtIndex:3]], c, NO, dir)]; [o appendAttributedString:KDStr(@"\n", c)];
            [o addAttribute:NSParagraphStyleAttributeName value:p range:NSMakeRange(st, o.length - st)]; continue;
        }
        if ([t hasPrefix:@">"]) { [o appendAttributedString:KDStr(@"▎ ", KDOrange())]; [o appendAttributedString:inl([[t substringFromIndex:1] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet], KDDim(), NO, dir)]; [o appendAttributedString:KDStr(@"\n", c)]; continue; }
        [o appendAttributedString:inl(l, c, NO, dir)]; [o appendAttributedString:KDStr(@"\n", c)];
    }
    while (o.length && [o.string characterAtIndex:o.length - 1] == '\n') [o deleteCharactersInRange:NSMakeRange(o.length - 1, 1)];
    return o;
}
