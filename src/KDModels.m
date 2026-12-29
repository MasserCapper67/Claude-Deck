#import "KDModels.h"
#import "KDTheme.h"
#import "KDProcess.h"
#import "KDMascots.h"
#import <sys/stat.h>
#import <fcntl.h>
@implementation KDProvider @end
static NSString *dir(void) {
#ifdef KD_TEST
    if (getenv("KD_MODELS")) return @(getenv("KD_MODELS"));
    return @"/var/jb/tmp/claudedeck-test-models";   // tests never see the user's keys
#else
    return KD_HOME @"/.config/claudedeck";
#endif
}
static NSString *file(NSString *n) { return [dir() stringByAppendingPathComponent:n]; }
static NSString *S(id x) { return [x isKindOfClass:NSString.class] && [x length] ? x : nil; }
/// Never readable by others, not even for a moment.
static BOOL writePrivate(NSData *d, NSString *path) {
    [NSFileManager.defaultManager createDirectoryAtPath:dir() withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions: @0700} error:nil]; chmod(dir().fileSystemRepresentation, 0700);
    NSString *t = [path stringByAppendingString:@".new"]; unlink(t.fileSystemRepresentation); int fd = open(t.fileSystemRepresentation, O_WRONLY | O_CREAT | O_EXCL, 0600); if (fd < 0) return NO;
    BOOL ok = write(fd, d.bytes, d.length) == (ssize_t)d.length; close(fd); return ok && !rename(t.fileSystemRepresentation, path.fileSystemRepresentation);
}
static NSArray<KDProvider *> *all; static NSString *allFrom;
@interface KDNoRedirect : NSObject <NSURLSessionTaskDelegate> @end   // the key goes to the address the user typed and nowhere else
@implementation KDNoRedirect - (void)URLSession:(NSURLSession *)s task:(NSURLSessionTask *)t willPerformHTTPRedirection:(NSHTTPURLResponse *)r newRequest:(NSURLRequest *)q completionHandler:(void (^)(NSURLRequest *))d { d(nil); } @end
@implementation KDModels
+ (NSArray<KDProvider *> *)providers {
    if (all && [allFrom isEqual:dir()]) return all; NSMutableArray *a = [NSMutableArray array]; NSData *d = [NSData dataWithContentsOfFile:file(@"models.json")]; NSArray *j = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil;
    for (NSDictionary *x in [j isKindOfClass:NSArray.class] ? j : @[]) {
        if (![x isKindOfClass:NSDictionary.class]) continue; KDProvider *p = [KDProvider new]; p.pid = S(x[@"id"]); p.name = S(x[@"name"]); p.url = S(x[@"url"]); p.key = S(x[@"key"]); p.color = S(x[@"color"]); NSMutableArray *m = [NSMutableArray array]; for (id n in [x[@"models"] isKindOfClass:NSArray.class] ? x[@"models"] : @[]) if (S(n)) [m addObject:n]; p.models = m;
        NSMutableDictionary *e = [NSMutableDictionary dictionary]; if ([x[@"extra"] isKindOfClass:NSDictionary.class]) for (id k in x[@"extra"]) if (S(k) && S(x[@"extra"][k])) e[k] = x[@"extra"][k]; p.extra = e; if (p.pid && p.name && p.url && m.count) [a addObject:p];
    }
    all = a; allFrom = dir(); return a;
}
+ (KDProvider *)deepSeek {   // https://api-docs.deepseek.com/quick_start/agent_integrations/claude_code
    KDProvider *p = [KDProvider new]; p.pid = @"deepseek"; p.name = @"DeepSeek"; p.url = @"https://api.deepseek.com/anthropic"; p.models = @[@"deepseek-flash[1m]", @"deepseek-v4-pro[1m]"]; p.extra = @{@"CLAUDE_CODE_AUTO_COMPACT_WINDOW": @"786432"}; return p;
}
+ (NSString *)cleanURL:(NSString *)s {
    s = [s stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; if (s.length && ![s containsString:@"://"]) s = [@"https://" stringByAppendingString:s]; while ([s hasSuffix:@"/"]) s = [s substringToIndex:s.length - 1];
    for (NSString *x in @[@"/v1/messages", @"/v1"]) if ([s hasSuffix:x]) s = [s substringToIndex:s.length - x.length]; NSURLComponents *c = [NSURLComponents componentsWithString:s]; NSString *h = c.host.lowercaseString; if (!h.length || c.user || c.password || c.query || c.fragment || [s rangeOfCharacterFromSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].location != NSNotFound) return nil;
    BOOL home = [h isEqual:@"localhost"] || [h rangeOfString:@"^(127\\.|10\\.|192\\.168\\.|172\\.(1[6-9]|2[0-9]|3[01])\\.)[0-9.]+$" options:NSRegularExpressionSearch].length || [h hasSuffix:@".local"];
    return [c.scheme isEqual:@"https"] || ([c.scheme isEqual:@"http"] && home) ? s : nil;   // without encryption only at home
}
+ (NSString *)save:(KDProvider *)p {
    NSCharacterSet *odd = [NSCharacterSet characterSetWithRange:NSMakeRange(33, 94)].invertedSet; p.key = [p.key stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; p.name = [p.name stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!p.name.length) return @"Give it a name."; if (!(p.url = [self cleanURL:p.url])) return @"The address has to start with https:// (http:// works only for a computer in your own network).";
    if (!p.key.length) return @"The key is missing."; if ([p.key rangeOfCharacterFromSet:odd].location != NSNotFound) return @"The key has a space or another character that doesn't belong there. Copy it again."; if (!p.models.count) return @"Type the name of at least one model.";
    for (NSString *m in p.models) if ([m rangeOfCharacterFromSet:odd].location != NSNotFound || [m hasPrefix:@"-"]) return [NSString stringWithFormat:@"“%@” isn't a model name.", m];
    NSMutableArray<KDProvider *> *a = [self.providers mutableCopy];
    if (!p.pid) { NSString *b = [[p.name.lowercaseString componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyz0123456789"].invertedSet] componentsJoinedByString:@""]; if (!b.length) b = @"model"; NSString *n = b; for (int i = 2; [[a valueForKey:@"pid"] containsObject:n] || [n isEqual:@"deepseek"]; i++) n = [b stringByAppendingFormat:@"%d", i]; p.pid = n; }
    NSUInteger i = [[a valueForKey:@"pid"] indexOfObject:p.pid]; if (i == NSNotFound) [a addObject:p]; else a[i] = p; return [self store:a] ? nil : @"It couldn't be saved.";
}
+ (BOOL)store:(NSArray<KDProvider *> *)a {
    NSMutableArray *j = [NSMutableArray array]; for (KDProvider *p in a) [j addObject:@{@"id": p.pid, @"name": p.name, @"url": p.url, @"key": p.key ?: @"", @"models": p.models, @"extra": p.extra ?: @{}, @"color": p.color ?: @""}];
    if (!writePrivate([NSJSONSerialization dataWithJSONObject:j options:NSJSONWritingPrettyPrinted error:nil], file(@"models.json"))) { all = nil; return NO; } all = a.copy; allFrom = dir(); [NSNotificationCenter.defaultCenter postNotificationName:@"KDModels" object:nil]; return YES;
}
+ (void)remove:(NSString *)pid {
    [self store:[self.providers filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(KDProvider *p, id b) { return ![p.pid isEqual:pid]; }]]]; unlink(file([pid stringByAppendingPathExtension:@"env"]).fileSystemRepresentation);
    if ([[NSUserDefaults.standardUserDefaults stringForKey:@"otherModel"] hasPrefix:[NSString stringWithFormat:@"other/%@/", pid]]) [NSUserDefaults.standardUserDefaults removeObjectForKey:@"otherModel"];
}
+ (BOOL)isOther:(NSString *)v { return [v hasPrefix:@"other/"]; }
+ (NSArray *)split:(NSString *)v { if (![self isOther:v]) return nil; NSRange r = [v rangeOfString:@"/" options:0 range:NSMakeRange(6, v.length - 6)]; return r.location == NSNotFound ? nil : @[[v substringWithRange:NSMakeRange(6, r.location - 6)], [v substringFromIndex:r.location + 1]]; }
+ (KDProvider *)providerOf:(NSString *)v { NSString *i = [self split:v][0]; for (KDProvider *p in self.providers) if ([p.pid isEqual:i]) return p; return nil; }
+ (NSString *)modelOf:(NSString *)v { return [self isOther:v] ? [self split:v][1] : v; }
+ (NSString *)titleOf:(NSString *)v { NSString *m = [[self modelOf:v] stringByReplacingOccurrencesOfString:@"[1m]" withString:@""]; NSDictionary *n = @{@"deepseek-flash": @"DeepSeek Flash", @"deepseek-v4-pro": @"DeepSeek V4 Pro"}; return n[m ?: @""] ?: m ?: @"model"; }
/// By address first, then by name, then by model: OpenRouter is OpenRouter whatever it runs, and a server at home is known by its models.
+ (KDLook *)lookOf:(NSString *)v { if (![self isOther:v]) return KDLook.claude; KDProvider *p = [self providerOf:v]; return [self lookOfName:p ? [NSString stringWithFormat:@"%@ %@", p.pid, p.name] : [self split:v][0] url:p.url model:[self modelOf:v] color:p.color]; }
+ (KDLook *)lookOfName:(NSString *)name url:(NSString *)url model:(NSString *)model color:(NSString *)color {
    NSString *h = [NSURLComponents componentsWithString:[self cleanURL:url ?: @""] ?: @""].host.lowercaseString; NSArray *t = @[@[@"openrouter", @[@"openrouter.ai"], @[@"openrouter"]], @[@"deepseek", @[@"deepseek.com"], @[@"deepseek"]], @[@"qwen", @[@"aliyuncs.com", @"qwen.ai"], @[@"qwen"]], @[@"glm", @[@"z.ai", @"bigmodel.cn"], @[@"glm", @"zhipu"]], @[@"kimi", @[@"moonshot.ai", @"moonshot.cn", @"kimi.com"], @[@"kimi", @"moonshot"]]]; NSString *found = nil;
    for (NSArray *x in t) for (NSString *d in x[1]) if (!found && ([h isEqual:d] || [h hasSuffix:[@"." stringByAppendingString:d]])) found = x[0];
    for (NSString *s in @[name ?: @"", model ?: @""]) for (NSArray *x in t) for (NSString *w in x[2]) if (!found && [s.lowercaseString containsString:w]) found = x[0];
    return [[KDLook named:found ?: @"other"] withColor:color];
}
+ (NSString *)value:(NSString *)m of:(KDProvider *)p { return [NSString stringWithFormat:@"other/%@/%@", p.pid, m]; }
+ (NSArray<NSArray *> *)choices { NSMutableArray *a = [NSMutableArray array]; for (KDProvider *p in self.providers) for (NSString *m in p.models) { NSString *v = [self value:m of:p], *t = [self titleOf:v]; [a addObject:@[v, [t.lowercaseString hasPrefix:p.name.lowercaseString] ? t : [NSString stringWithFormat:@"%@ · %@", t, p.name]]]; } return a; }
+ (NSString *)find:(NSString *)n also:(BOOL)titles {
    NSString *(^bare)(NSString *) = ^(NSString *s) { return [s.lowercaseString stringByReplacingOccurrencesOfString:@"[1m]" withString:@""]; }; if (!n.length) return nil;
    for (KDProvider *p in self.providers) { for (NSString *m in p.models) { NSString *v = [self value:m of:p]; if ([bare(m) isEqual:bare(n)] || (titles && ([[self titleOf:v].lowercaseString isEqual:n.lowercaseString] || [v isEqual:n]))) return v; } if (titles && [p.name.lowercaseString isEqual:n.lowercaseString]) return [self value:p.models[0] of:p]; } return nil;
}
+ (NSString *)valueForTyped:(NSString *)n { return [self find:n also:YES]; }
+ (NSString *)valueForSaved:(NSString *)m { return [self find:m also:NO]; }
+ (NSDictionary *)environmentOf:(NSString *)v {
    KDProvider *p = [self providerOf:v]; if (!p.key.length || !p.url.length || !p.models.count) return nil; NSString *small = [p.models[0] stringByReplacingOccurrencesOfString:@"[1m]" withString:@""];
    NSMutableDictionary *e = [NSMutableDictionary dictionaryWithDictionary:p.extra ?: @{}]; [e addEntriesFromDictionary:@{@"ANTHROPIC_BASE_URL": p.url, @"ANTHROPIC_AUTH_TOKEN": p.key, @"ANTHROPIC_DEFAULT_OPUS_MODEL": p.models[0], @"ANTHROPIC_DEFAULT_SONNET_MODEL": p.models[0], @"ANTHROPIC_DEFAULT_HAIKU_MODEL": small, @"CLAUDE_CODE_SUBAGENT_MODEL": small}]; return e;
}
+ (NSString *)terminalPrefixOf:(NSString *)v {
    NSDictionary *e = [self environmentOf:v]; if (!e) return nil; NSMutableString *s = [NSMutableString string]; for (NSString *k in e) [s appendFormat:@"%@=%@\n", k, KDQuote(e[k])]; NSString *f = file([[self providerOf:v].pid stringByAppendingPathExtension:@"env"]);
    return writePrivate([s dataUsingEncoding:4], f) ? [NSString stringWithFormat:@"set -a; . %@; set +a; ", KDQuote(f)] : nil;
}
+ (void)check:(KDProvider *)p done:(void (^)(NSString *, BOOL))done {
    NSString *u = [self cleanURL:p.url], *k = [p.key stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; if (!u || !k.length || !p.models.count) { done(@"Something is missing.", YES); return; }
    NSMutableURLRequest *q = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:[u stringByAppendingString:@"/v1/messages"]] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:30]; q.HTTPMethod = @"POST"; [q setValue:[@"Bearer " stringByAppendingString:k] forHTTPHeaderField:@"Authorization"]; [q setValue:@"application/json" forHTTPHeaderField:@"Content-Type"]; [q setValue:@"2023-06-01" forHTTPHeaderField:@"anthropic-version"]; [q setValue:@"model-check" forHTTPHeaderField:@"User-Agent"];
    NSString *m = [p.models[0] stringByReplacingOccurrencesOfString:@"[1m]" withString:@""]; q.HTTPBody = [NSJSONSerialization dataWithJSONObject:@{@"model": m, @"max_tokens": @16, @"messages": @[@{@"role": @"user", @"content": @"Say ok"}]} options:0 error:nil];
    NSURLSession *ses = [NSURLSession sessionWithConfiguration:NSURLSessionConfiguration.ephemeralSessionConfiguration delegate:[KDNoRedirect new] delegateQueue:nil];
    [[ses dataTaskWithRequest:q completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
        NSInteger c = [r isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)r).statusCode : 0; NSDictionary *j = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil; if (![j isKindOfClass:NSDictionary.class]) j = nil; id err = j[@"error"]; NSString *say = S([err isKindOfClass:NSDictionary.class] ? err[@"message"] : err), *t = nil; if (say.length > 200) say = [say substringToIndex:[say rangeOfComposedCharacterSequenceAtIndex:200].location]; if (say && [say containsString:k]) say = nil; BOOL sure = NO;
        if (e) t = [NSString stringWithFormat:@"%@ didn't answer: %@", p.name, e.localizedDescription];
        else if (c == 401 || c == 403) { t = [NSString stringWithFormat:@"%@ doesn't accept this key. Copy it again, or make a new one.", p.name]; sure = YES; }
        else if (c == 402) t = [NSString stringWithFormat:@"The key works, but there is no money in this %@ account. Add some before you use it.", p.name];
        else if (c == 404 && !say) t = @"There is no service for Claude Code at this address. It often ends in /anthropic.";
        else if (c != 200) t = [NSString stringWithFormat:@"%@ answered with an error (%ld)%@", p.name, (long)c, say ? [@": " stringByAppendingString:say] : @"."];
        else if (![j[@"content"] isKindOfClass:NSArray.class]) t = @"The answer isn't in the format Claude Code needs. The address may be wrong, or the service speaks only OpenAI's format.";
        dispatch_async(dispatch_get_main_queue(), ^{ done(t, sure); });
    }] resume]; [ses finishTasksAndInvalidate];
}
+ (NSString *)defaultModel { NSUserDefaults *u = NSUserDefaults.standardUserDefaults; NSString *o = [u stringForKey:@"otherModel"]; return o && [self providerOf:o] ? o : [u stringForKey:@"model"]; }   // kept apart: versions before 1.10 don't know such names
+ (void)setDefaultModel:(NSString *)v { NSUserDefaults *u = NSUserDefaults.standardUserDefaults; if ([self isOther:v]) [u setObject:v forKey:@"otherModel"]; else { [u removeObjectForKey:@"otherModel"]; [u setObject:v forKey:@"model"]; } }
+ (NSString *)defaultForSaved:(NSString *)path {
    NSString *claude = [NSUserDefaults.standardUserDefaults stringForKey:@"model"], *found = nil; NSFileHandle *h = path ? [NSFileHandle fileHandleForReadingAtPath:path] : nil; if (!h) return claude;
    unsigned long long end = [h seekToEndOfFile], n = MIN(end, 2 << 20); [h seekToFileOffset:end - n]; NSData *d = [h readDataOfLength:(NSUInteger)n]; [h closeFile]; NSData *nl = [@"\n" dataUsingEncoding:4], *mark = [@"\"type\":\"assistant\"" dataUsingEncoding:4]; NSUInteger to = d.length;
    while (to && !found) { NSRange r = [d rangeOfData:nl options:NSDataSearchBackwards range:NSMakeRange(0, to)]; NSUInteger from = r.location == NSNotFound ? 0 : r.location + 1; NSData *l = [d subdataWithRange:NSMakeRange(from, to - from)]; to = from ? from - 1 : 0;
        if (!l.length || [l rangeOfData:mark options:0 range:NSMakeRange(0, l.length)].location == NSNotFound) continue; NSDictionary *j = [NSJSONSerialization JSONObjectWithData:l options:0 error:nil]; if (![j isKindOfClass:NSDictionary.class] || ![j[@"type"] isEqual:@"assistant"] || [j[@"isSidechain"] boolValue] || ![j[@"message"] isKindOfClass:NSDictionary.class]) continue; NSString *m = S(j[@"message"][@"model"]); if (m && ![m hasPrefix:@"<"]) found = m; }
    return [self valueForSaved:found] ?: claude;
}
@end

@interface KDMascotView : UIView @property (nonatomic) KDLook *look; @end
@implementation KDMascotView - (void)setLook:(KDLook *)l { _look = l; self.backgroundColor = KDHex(l.bg); self.accessibilityLabel = l.mascot; [self setNeedsDisplay]; } - (void)drawRect:(CGRect)r { [KDMascots drawPose:KDPose(_look.mascot) at:CGPointMake(9, 9) pixel:4 skin:KDHex(_look.skin)]; } @end
@implementation KDModelForm { KDMascotView *_pet; NSString *_color; NSArray<UIButton *> *_dots; KDProvider *_p; BOOL _preset; void (^_done)(KDProvider *); UITextField *_name, *_url, *_model, *_key; UILabel *_msg; UIButton *_save, *_any; }
- (instancetype)initWith:(KDProvider *)p preset:(BOOL)b done:(void (^)(KDProvider *))d { if ((self = [super init])) { _p = p; _preset = b; _done = [d copy]; self.title = p.name.length ? p.name : @"Other model"; self.modalPresentationStyle = UIModalPresentationFormSheet; } return self; }
- (UILabel *)label:(NSString *)t color:(UIColor *)c { UILabel *l = [UILabel new]; l.text = t; l.font = KDMono(13, NO); l.textColor = c; l.numberOfLines = 0; return l; }
- (UITextField *)field:(NSString *)hint value:(NSString *)v { UITextField *f = [UITextField new]; f.font = KDMono(14, NO); f.textColor = KDText(); f.tintColor = KDOrange(); f.attributedPlaceholder = KDStr(hint, KDDim()); f.text = v; f.autocapitalizationType = UITextAutocapitalizationTypeNone; f.autocorrectionType = UITextAutocorrectionTypeNo; f.smartQuotesType = UITextSmartQuotesTypeNo; f.smartDashesType = UITextSmartDashesTypeNo; f.spellCheckingType = UITextSpellCheckingTypeNo; f.keyboardAppearance = UIKeyboardAppearanceDark; f.clearButtonMode = UITextFieldViewModeWhileEditing; f.layer.borderWidth = 1; KDBorder(f, KDLine()); f.layer.cornerRadius = 4; f.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 1)]; f.leftViewMode = UITextFieldViewModeAlways; [f.heightAnchor constraintEqualToConstant:42].active = YES; return f; }
/// The mascot follows from what is typed; the colour can be chosen.
- (UIView *)colors {
    _color = _p.color.length ? _p.color : nil; _pet = [KDMascotView new]; _pet.layer.cornerRadius = 4; _pet.clipsToBounds = YES; _pet.isAccessibilityElement = YES; [_pet.widthAnchor constraintEqualToConstant:90].active = YES; [_pet.heightAnchor constraintEqualToConstant:66].active = YES; NSMutableArray *a = [NSMutableArray array]; __weak typeof(self) w = self;
    NSArray *names = @[@"Automatic", @"Grey", @"Light blue", @"Blue", @"Purple", @"Pink", @"Red", @"Gold", @"Green", @"Teal"]; for (NSUInteger i = 0; i <= KDLook.swatches.count; i++) { NSString *h = i ? KDLook.swatches[i - 1] : nil; UIButton *b = KDButton(i ? @"" : @"auto", KDText(), ^{ typeof(self) s = w; if (s) { s->_color = h; [s recolor]; } }); if (h) { UIButtonConfiguration *c = b.configuration; c.background.backgroundColor = KDHex((uint32_t)strtoul(h.UTF8String, NULL, 16)); b.configuration = c; } [b.widthAnchor constraintEqualToConstant:i ? 40 : 58].active = YES; [b.heightAnchor constraintEqualToConstant:30].active = YES; b.accessibilityLabel = names[i]; [a addObject:b]; } _dots = a;
    UIStackView *l = [UIStackView new]; l.axis = UILayoutConstraintAxisVertical; l.alignment = UIStackViewAlignmentLeading; l.spacing = 6; for (int i = 0; i < 2; i++) { UIStackView *x = [[UIStackView alloc] initWithArrangedSubviews:[a subarrayWithRange:NSMakeRange(i * 5, 5)]]; x.spacing = 6; [l addArrangedSubview:x]; } UIStackView *r = [[UIStackView alloc] initWithArrangedSubviews:@[_pet, l, [UIView new]]]; r.spacing = 12; r.alignment = UIStackViewAlignmentCenter; for (UITextField *f in @[_name, _url, _model]) [f addTarget:self action:@selector(recolor) forControlEvents:UIControlEventEditingChanged]; [self recolor]; return r;
}
- (void)recolor {
    _pet.look = [KDModels lookOfName:[NSString stringWithFormat:@"%@ %@", _p.pid ?: @"", _name.text] url:_url.text model:_model.text color:_color];
    [_dots enumerateObjectsUsingBlock:^(UIButton *b, NSUInteger i, BOOL *z) { BOOL on = i ? [KDLook.swatches[i - 1] isEqual:self->_color] : !self->_color; UIButtonConfiguration *c = b.configuration; c.background.strokeColor = on ? KDText() : KDLine(); c.background.strokeWidth = on ? 3 : 1; b.configuration = c; b.accessibilityTraits = on ? UIAccessibilityTraitButton | UIAccessibilityTraitSelected : UIAccessibilityTraitButton; }];
}
- (void)viewDidLoad {
    [super viewDidLoad]; self.view.backgroundColor = KDBg(); __weak typeof(self) w = self; UIStackView *s = [UIStackView new]; s.axis = UILayoutConstraintAxisVertical; s.spacing = 8; NSString *who = _p.name.length ? _p.name : @"that company"; BOOL has = _p.key.length > 0;
    if (_preset) [s addArrangedSubview:[self label:[NSString stringWithFormat:@"%@\n\nMake an API key at platform.deepseek.com, under API keys, and add some money there. Then paste the key here.", @"Adds DeepSeek Flash and DeepSeek V4 Pro. Both work with Claude Code's own tools."] color:KDText()]];
    else { [s addArrangedSubview:[self label:@"Works with every service that offers an address for Claude Code (Anthropic format)." color:KDText()]]; [s addArrangedSubview:[self label:@"Name" color:KDOrange()]]; [s addArrangedSubview:_name = [self field:@"My provider" value:_p.name]]; [s addArrangedSubview:[self label:@"Address" color:KDOrange()]]; [s addArrangedSubview:_url = [self field:@"https://api.example.com/anthropic" value:_p.url]]; _url.keyboardType = UIKeyboardTypeURL; [s addArrangedSubview:[self label:@"Models, separated by commas. The first one also does small jobs." color:KDOrange()]]; [s addArrangedSubview:_model = [self field:@"model-name" value:[_p.models componentsJoinedByString:@", "]]]; [s addArrangedSubview:[self label:@"Colour" color:KDOrange()]]; [s addArrangedSubview:[self colors]]; }
    [s addArrangedSubview:[self label:@"API key" color:KDOrange()]]; _key = [self field:has ? @"Saved. Leave empty to keep it" : @"sk-…" value:nil]; _key.secureTextEntry = YES; _key.textContentType = UITextContentTypeOneTimeCode; _key.accessibilityLabel = @"API key"; UIButton *paste = KDButton(@"paste", KDOrange(), ^{ typeof(self) x = w; NSString *t = KDPasteboard().string; if (x && t.length) x->_key.text = [t stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; }); [paste setContentCompressionResistancePriority:1000 forAxis:0]; [paste setContentHuggingPriority:1000 forAxis:0]; UIStackView *kr = [[UIStackView alloc] initWithArrangedSubviews:@[_key, paste]]; kr.spacing = 8; [s addArrangedSubview:kr];
    _msg = [self label:nil color:KDRed()]; _msg.hidden = YES; [s addArrangedSubview:_msg]; _save = KDButton(@"Check and save", KDGreen(), ^{ [w go:NO]; }); _any = KDButton(@"Save anyway", KDYellow(), ^{ [w go:YES]; }); _any.hidden = YES; UIView *gap = [UIView new]; UIStackView *b = [[UIStackView alloc] initWithArrangedSubviews:@[_save, _any, gap, KDButton(@"Cancel", KDDim(), ^{ [w dismissViewControllerAnimated:YES completion:nil]; })]]; b.spacing = 8; [s addArrangedSubview:b];
    [s setCustomSpacing:16 afterView:_msg]; [s setCustomSpacing:16 afterView:kr]; [s setCustomSpacing:18 afterView:b];
    [s addArrangedSubview:[self label:[NSString stringWithFormat:@"· Chats with these models go to %@ instead of Anthropic: your messages, the files Claude reads and the output of commands.\n· %@ bills you for them. They don't use your Claude plan.\n· The key is stored on this iPad only, in a file that other users and normal apps can't read. Commands that run in such a chat could read it.", who, _p.name.length ? _p.name : @"It"] color:KDDim()]];
    UILabel *t = [self label:[@"✻ " stringByAppendingString:has ? self.title : _preset ? @"Add DeepSeek" : @"Add another model"] color:KDOrange()]; t.font = KDMono(17, YES); [s insertArrangedSubview:t atIndex:0]; [s setCustomSpacing:14 afterView:t];
    UIScrollView *v = [UIScrollView new]; v.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive; for (UIView *x in @[v, s]) x.translatesAutoresizingMaskIntoConstraints = NO; [self.view addSubview:v]; [v addSubview:s]; UILayoutGuide *g = self.view.safeAreaLayoutGuide, *c = v.contentLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[[v.topAnchor constraintEqualToAnchor:g.topAnchor], [v.bottomAnchor constraintEqualToAnchor:g.bottomAnchor], [v.leadingAnchor constraintEqualToAnchor:g.leadingAnchor], [v.trailingAnchor constraintEqualToAnchor:g.trailingAnchor], [s.topAnchor constraintEqualToAnchor:c.topAnchor constant:22], [s.bottomAnchor constraintEqualToAnchor:c.bottomAnchor constant:-22], [s.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:22], [s.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-22], [s.widthAnchor constraintEqualToAnchor:v.frameLayoutGuide.widthAnchor constant:-44]]];
}
- (void)say:(NSString *)t color:(UIColor *)c { _msg.text = t; _msg.textColor = c; _msg.hidden = !t; }
- (void)go:(BOOL)anyway {
    KDProvider *n = [KDProvider new]; n.pid = _p.pid; n.name = _name ? _name.text : _p.name; n.url = _url ? _url.text : _p.url; n.extra = _p.extra; n.key = _key.text.length ? _key.text : _p.key; n.models = _p.models; n.color = _name ? _color : _p.color; _any.hidden = YES;
    if (_model) { NSMutableArray *m = [NSMutableArray array]; for (NSString *x in [_model.text componentsSeparatedByString:@","]) { NSString *y = [x stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; if (y.length && ![m containsObject:y]) [m addObject:y]; } n.models = m; }
    if (_url && _p.key.length && !_key.text.length && ![[KDModels cleanURL:_url.text] isEqual:_p.url]) { [self say:@"The address is new, so type the key again. This way it can't end up at the wrong place." color:KDRed()]; return; }
    void (^keep)(void) = ^{ NSString *e = [KDModels save:n]; if (e) { [self say:e color:KDRed()]; return; } [self.view endEditing:YES]; void (^d)(KDProvider *) = self->_done; if (self.presentingViewController) [self dismissViewControllerAnimated:YES completion:^{ if (d) d(n); }]; else if (d) d(n); };
    if (anyway) { keep(); return; } if (!n.key.length) { [self say:@"The key is missing." color:KDRed()]; return; } if (![KDModels cleanURL:n.url]) { [self say:@"The address has to start with https:// (http:// works only for a computer in your own network)." color:KDRed()]; return; }
    [self say:[NSString stringWithFormat:@"✻ Asking %@…", n.name.length ? n.name : @"the service"] color:KDDim()]; _save.enabled = NO; __weak typeof(self) w = self;
    [KDModels check:n done:^(NSString *e, BOOL sure) { typeof(self) s = w; if (!s) return; s->_save.enabled = YES; if (!e) { keep(); return; } [s say:e color:sure ? KDRed() : KDYellow()]; s->_any.hidden = sure; }];
}
@end
