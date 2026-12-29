#import "KDTranscript.h"
#import "KDTheme.h"
#import "KDMarkdown.h"
#define IS(x, C) [(x) isKindOfClass:[C class]]
static NSString *str(id x) { return IS(x, NSString) ? x : nil; }
NSArray *KDPatchFromStrings(NSString *a, NSString *b) {
    NSMutableArray *l = [NSMutableArray array];
    if (a.length) for (NSString *x in [a componentsSeparatedByString:@"\n"]) [l addObject:[@"-" stringByAppendingString:x]];
    if (b.length) for (NSString *x in [b componentsSeparatedByString:@"\n"]) [l addObject:[@"+" stringByAppendingString:x]];
    return @[@{@"lines": l}];
}
NSAttributedString *KDDiff(NSArray *hunks, NSUInteger max) {
    NSMutableAttributedString *o = [NSMutableAttributedString new]; NSUInteger shown = 0, total = 0;
    for (NSDictionary *h in hunks) if (IS(h, NSDictionary) && IS(h[@"lines"], NSArray)) total += [h[@"lines"] count];
    for (NSDictionary *h in hunks) {
        if (!IS(h, NSDictionary) || !IS(h[@"lines"], NSArray)) continue;
        long a = [h[@"oldStart"] longValue], b = [h[@"newStart"] longValue]; BOOL num = h[@"newStart"] != nil;
        if (shown && shown < max) [o appendAttributedString:KDStr(@"     ⋯\n", KDDim())];
        for (NSString *l in h[@"lines"]) {
            if (shown++ >= max) break;
            unichar k = l.length ? [l characterAtIndex:0] : ' '; long n = k == '-' ? a++ : b++; if (k == ' ') a++;
            NSString *t = num ? [NSString stringWithFormat:@"%4ld %@\n", n, l] : [l stringByAppendingString:@"\n"];
            NSMutableAttributedString *s = [KDStr(t, k == ' ' ? KDDim() : KDText()) mutableCopy];
            if (k == '+' || k == '-') [s addAttribute:NSBackgroundColorAttributeName value:KDHex(k == '+' ? 0x1F4D2B : 0x5C2230) range:NSMakeRange(0, s.length - 1)];
            [o appendAttributedString:s];
        }
    }
    if (total > max) [o appendAttributedString:KDStr([NSString stringWithFormat:@"… +%lu lines (tap to expand)\n", (unsigned long)(total - max)], KDDim())];
    if (o.length) [o deleteCharactersInRange:NSMakeRange(o.length - 1, 1)];
    return o;
}
@implementation KDItem { NSAttributedString *_cache; CGFloat _size; }
- (void)invalidate { _cache = nil; }
- (BOOL)expandable { return _kind == KDKindTool || _kind == KDKindTurn || (_kind == KDKindThinking && _text.length); }
- (NSAttributedString *)render { if (!_cache || _size != KDFontSize) { _size = KDFontSize; _cache = [self build]; } return _cache; }
- (NSString *)title {
    NSDictionary *i = _input; NSString *n = _tool ?: @"Tool", *arg = nil;
    if ([n isEqual:@"Edit"] || [n isEqual:@"MultiEdit"]) { n = @"Update"; arg = KDShortPath(str(i[@"file_path"])); }
    else if ([n isEqual:@"Grep"] || [n isEqual:@"Glob"]) { n = @"Search"; arg = str(i[@"pattern"]); }
    else if ([n isEqual:@"WebFetch"]) { n = @"Fetch"; arg = str(i[@"url"]); }
    else if ([n isEqual:@"WebSearch"]) { n = @"Web Search"; arg = str(i[@"query"]); }
    else if ([n isEqual:@"Task"] || [n isEqual:@"Agent"]) { n = str(i[@"subagent_type"]) ?: @"Agent"; arg = str(i[@"description"]); }
    else if ([n hasPrefix:@"mcp__"]) { NSArray *p = [n componentsSeparatedByString:@"__"]; n = [NSString stringWithFormat:@"%@ - %@ (MCP)", p.count > 1 ? p[1] : @"", p.lastObject]; }
    if (!arg) for (NSString *k in @[@"command", @"file_path", @"notebook_path", @"path", @"query", @"url", @"skill", @"subject", @"description", @"prompt", @"pattern"]) if (str(i[k])) { arg = [k hasSuffix:@"path"] ? KDShortPath(i[k]) : i[k]; break; }
    if (!_expanded && arg.length > 220) arg = [[arg substringToIndex:[arg rangeOfComposedCharacterSequenceAtIndex:219].location] stringByAppendingString:@"…"];
    return arg ? [NSString stringWithFormat:@"%@\t(%@)", n, arg] : n;
}
- (NSAttributedString *)build {
    NSMutableAttributedString *o = [NSMutableAttributedString new]; void (^add)(NSAttributedString *) = ^(NSAttributedString *a) { [o appendAttributedString:a]; };
    CGFloat cw = [@"0" sizeWithAttributes:@{NSFontAttributeName: KDMono(KDFontSize, NO)}].width;
    switch (_kind) {
        case KDKindBanner: add(KDStr(_text, KDDim())); break;   // the chat draws it as KDClawdHeader
        case KDKindUser: add(KDStrB(@"> ", KDDim())); add(KDStr(_text, KDText())); break;
        case KDKindText: {
            add(KDStr(@"● ", KDText())); add(KDMarkdownActions(_text ?: @"", KDText(), _folder));
            if (_streaming) add(KDStr(@"▌", KDOrange()));
            [o enumerateAttribute:NSParagraphStyleAttributeName inRange:NSMakeRange(0, o.length) options:0 usingBlock:^(NSParagraphStyle *p, NSRange r, BOOL *s) {
                NSMutableParagraphStyle *q = p ? [p mutableCopy] : [NSMutableParagraphStyle new]; q.headIndent += cw * 2; q.firstLineHeadIndent = cw * 2; q.lineSpacing = 2;
                [o addAttribute:NSParagraphStyleAttributeName value:q range:r];
            }];
            NSRange first = [o.string paragraphRangeForRange:NSMakeRange(0, 0)]; NSMutableParagraphStyle *q = [NSMutableParagraphStyle new]; q.headIndent = cw * 2; q.lineSpacing = 2;
            [o addAttribute:NSParagraphStyleAttributeName value:q range:first];
            break;
        }
        case KDKindThinking: {
            NSMutableDictionary *a = [@{NSFontAttributeName: KDMono(KDFontSize, NO), NSForegroundColorAttributeName: KDDim(), NSObliquenessAttributeName: @0.15} mutableCopy];
            NSString *t = _text.length ? (_expanded || _streaming ? [@"✻ Thinking…\n" stringByAppendingString:_text] : @"✻ Thought for a moment (tap to read)") : @"✻ Thinking…";
            add([[NSAttributedString alloc] initWithString:t attributes:a]); break;
        }
        case KDKindNote: add(KDStr(@"  ⎿  ", KDDim())); add(KDMarkdown(_text ?: @"", KDDim())); break;
        case KDKindTurn: {   // input: seconds, end, out, think, fresh, cached, calls, agents, agentTokens
            long long (^n)(NSString *) = ^(NSString *k) { return [self->_input[k] longLongValue]; }; NSArray *v = @[@"Brewed", @"Cooked", @"Baked", @"Churned", @"Crunched", @"Cogitated", @"Sautéed"]; NSDate *e = _input[@"end"]; NSString *at = @"";
            if (e && [NSCalendar.currentCalendar isDateInToday:e]) at = [@" · done " stringByAppendingString:[NSDateFormatter localizedStringFromDate:e dateStyle:NSDateFormatterNoStyle timeStyle:NSDateFormatterShortStyle]];
            add(KDStr([NSString stringWithFormat:@"✻ %@ for %@ · ↓ %@%@ tokens%@%@", v[n(@"out") % v.count], KDDuration([_input[@"seconds"] doubleValue]), n(@"rough") ? @"~" : @"", KDTokens(n(@"out")), n(@"agentTokens") ? [NSString stringWithFormat:@" · agents %@", KDTokens(n(@"agentTokens"))] : @"", at], KDDim())); add(KDStr(_expanded ? @"  −" : @"  +", KDDim()));
            if (!_expanded) break; void (^row)(NSString *, NSString *, NSString *) = ^(NSString *a, NSString *b, NSString *c) { add(KDStr([@"\n  " stringByAppendingString:[a stringByPaddingToLength:14 withString:@" " startingAtIndex:0]], KDDim())); add(KDStr([b stringByPaddingToLength:MAX(8, b.length) withString:@" " startingAtIndex:0], KDText())); add(KDStr(c, KDDim())); };
            row(@"↓ written", [n(@"rough") ? @"~" : @"" stringByAppendingString:KDTokens(n(@"out"))], n(@"rough") ? @"estimated: the reply was interrupted" : n(@"think") ? [NSString stringWithFormat:@"%@ of it thinking", KDTokens(n(@"think"))] : @""); row(@"↑ new input", KDTokens(n(@"fresh")), @"read for the first time"); row(@"↑ from cache", KDTokens(n(@"cached")), @"read again, costs about a tenth");
            if (n(@"agents")) row(@"subagents", KDTokens(n(@"agentTokens")), [NSString stringWithFormat:@"%lld agent%@, not in the numbers above", n(@"agents"), n(@"agents") == 1 ? @"" : @"s"]); row(@"requests", [NSString stringWithFormat:@"%lld", n(@"calls")], @"each one reads the whole conversation"); break;
        }
        case KDKindError: add(KDStr(@"● ", KDRed())); add(KDStr(_text, KDRed())); break;
        case KDKindTool: {
            BOOL done = _result != nil; add(KDStr(@"● ", !done ? KDDim() : _isError ? KDRed() : KDGreen()));
            NSArray *t = [[self title] componentsSeparatedByString:@"\t"]; add(KDStrB(t[0], KDText()));
            if (t.count > 1) add(KDStr([[t subarrayWithRange:NSMakeRange(1, t.count - 1)] componentsJoinedByString:@" "], KDText()));
            if (_children) add(KDStr([NSString stringWithFormat:@"\n  ⎿  %ld tool uses", (long)_children], KDDim()));
            if (!done) { add(KDStr(@"\n  ⎿  Running…", KDDim())); break; }
            if (_patch.count && !_isError) {
                NSUInteger p = 0, m = 0; for (NSDictionary *h in _patch) for (NSString *l in h[@"lines"]) { if ([l hasPrefix:@"+"]) p++; else if ([l hasPrefix:@"-"]) m++; }
                add(KDStr([NSString stringWithFormat:@"\n  ⎿  +%lu −%lu lines\n", (unsigned long)p, (unsigned long)m], KDDim())); add(KDDiff(_patch, _expanded ? 2000 : 14)); break;
            }
            NSString *r = [_result stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            NSArray<NSString *> *L = [r componentsSeparatedByString:@"\n"];
            if (!_expanded && ([_tool isEqual:@"Read"] && !_isError)) { add(KDStr([NSString stringWithFormat:@"\n  ⎿  Read %lu lines (tap to expand)", (unsigned long)L.count], KDDim())); break; }
            NSUInteger cap = _expanded ? 1500 : 4; NSArray *S = L.count > cap ? [L subarrayWithRange:NSMakeRange(0, cap)] : L;
            NSString *body = [S componentsJoinedByString:@"\n     "]; NSUInteger cc = _expanded ? 60000 : 900; BOOL cut = body.length > cc;
            if (cut) body = [[body substringToIndex:[body rangeOfComposedCharacterSequenceAtIndex:cc].location] stringByAppendingString:@"…"];
            add(KDStr([@"\n  ⎿  " stringByAppendingString:body.length ? body : @"(No output)"], _isError ? KDRed() : KDDim()));
            if (L.count > cap) add(KDStr([NSString stringWithFormat:@"\n     … +%lu lines%@", (unsigned long)(L.count - cap), _expanded ? @"" : @" (tap to expand)"], KDDim()));
            break;
        }
    }
    return o;
}
@end

static NSString *strip(NSString *s, NSString *tag) {
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:[NSString stringWithFormat:@"<%@>.*?</%@>", tag, tag] options:NSRegularExpressionDotMatchesLineSeparators error:nil];
    return [re stringByReplacingMatchesInString:s options:0 range:NSMakeRange(0, s.length) withTemplate:@""];
}
static NSString *tagged(NSString *s, NSString *tag) {
    NSRange a = [s rangeOfString:[NSString stringWithFormat:@"<%@>", tag]]; if (a.location == NSNotFound) return nil;
    NSRange b = [s rangeOfString:[NSString stringWithFormat:@"</%@>", tag]]; if (b.location == NSNotFound || b.location < NSMaxRange(a)) return nil;
    return [[s substringWithRange:NSMakeRange(NSMaxRange(a), b.location - NSMaxRange(a))] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}
static NSString *flat(id c) {
    if (IS(c, NSString)) return c; NSMutableArray *a = [NSMutableArray array];
    if (IS(c, NSArray)) for (NSDictionary *b in c) if (IS(b, NSDictionary)) [a addObject:str(b[@"text"]) ?: [NSString stringWithFormat:@"[%@]", b[@"type"]]];
    return [a componentsJoinedByString:@"\n"];
}
static long long num(id x) { return IS(x, NSNumber) ? [x longLongValue] : 0; }
static NSDate *stamp(id x) { if (!IS(x, NSString)) return nil; static NSISO8601DateFormatter *f; static dispatch_once_t o; dispatch_once(&o, ^{ f = [NSISO8601DateFormatter new]; f.formatOptions = NSISO8601DateFormatWithInternetDateTime | NSISO8601DateFormatWithFractionalSeconds; }); return [f dateFromString:x]; }
@implementation KDTranscript { NSMutableDictionary<NSString *, NSDictionary *> *_usage; NSString *_reply; double _guess, _thought; BOOL _rough; long long _agents, _agentTokens; NSDate *_from, *_to; NSMutableDictionary<NSString *, KDItem *> *_tools; KDItem *_live; NSMutableSet *_seen; }
- (instancetype)init { if ((self = [super init])) { _items = [NSMutableArray array]; _changes = [NSMutableArray array]; _tools = [NSMutableDictionary dictionary]; _seen = [NSMutableSet set]; [self beginTurn]; } return self; }
#pragma mark Tokens
- (void)beginTurn { _usage = [NSMutableDictionary dictionary]; _reply = nil; _guess = _thought = 0; _rough = NO; _agents = _agentTokens = 0; _from = _to = nil; }
- (NSString *)lastText { for (KDItem *i in _items.reverseObjectEnumerator) if (i.kind == KDKindText || i.kind == KDKindError) return i.text; return nil; }
- (long long)turnTokens { long long n = 0; for (NSString *k in _usage) n += [k isEqual:_reply] ? MAX(num(_usage[k][@"output_tokens"]), (long long)(_guess + _thought)) : num(_usage[k][@"output_tokens"]); return n; }
- (void)count:(NSDictionary *)u for:(NSString *)i { if (i && IS(u, NSDictionary) && (!_usage[i] || num(u[@"output_tokens"]) >= num(_usage[i][@"output_tokens"]))) _usage[i] = u; }   // a reply comes in parts that repeat its usage; the first ones are not final
- (void)closeReply {   // an interrupted reply never gets its exact number: keep the estimate
    if (!_reply) return; NSDictionary *u = _usage[_reply]; long long g = _guess + _thought; if (g > num(u[@"output_tokens"])) { NSMutableDictionary *d = [u mutableCopy] ?: [NSMutableDictionary dictionary]; d[@"output_tokens"] = @(g); _usage[_reply] = d; _rough = YES; } _reply = nil; _guess = _thought = 0;
}
- (void)measure:(NSDictionary *)m {
    NSString *t = str(m[@"type"]);
    if ([t isEqual:@"stream_event"]) {
        NSDictionary *e = IS(m[@"event"], NSDictionary) ? m[@"event"] : nil; NSString *k = str(e[@"type"]);
        if ([k isEqual:@"message_start"] && IS(e[@"message"], NSDictionary)) { [self closeReply]; _reply = str(e[@"message"][@"id"]); [self count:e[@"message"][@"usage"] for:_reply]; }
        else if ([k isEqual:@"content_block_delta"] && IS(e[@"delta"], NSDictionary)) _guess += (str(e[@"delta"][@"text"]) ?: str(e[@"delta"][@"partial_json"]) ?: @"").length / 4.0;
        else if ([k isEqual:@"message_delta"] && _reply && IS(e[@"usage"], NSDictionary)) { NSMutableDictionary *u = [_usage[_reply] mutableCopy] ?: [NSMutableDictionary dictionary]; [u addEntriesFromDictionary:e[@"usage"]]; _usage[_reply] = u; if (IS(e[@"delta"], NSDictionary) && !str(e[@"delta"][@"stop_reason"])) [self closeReply]; else { _reply = nil; _guess = _thought = 0; } }
    } else if ([t isEqual:@"system"] && [m[@"subtype"] isEqual:@"thinking_tokens"]) _thought += num(m[@"estimated_tokens_delta"]);
    else if ([t isEqual:@"assistant"]) { NSDictionary *g = IS(m[@"message"], NSDictionary) ? m[@"message"] : nil; if (![g[@"model"] isEqual:@"<synthetic>"]) {
        NSDictionary *u = g[@"usage"]; if (_loading && !str(g[@"stop_reason"]) && IS(g[@"content"], NSArray) && IS(u, NSDictionary)) {   // saved after an interruption: the number is only a start value
            NSUInteger c = 0; for (NSDictionary *b in g[@"content"]) if (IS(b, NSDictionary)) c += (str(b[@"text"]) ?: str(b[@"thinking"]) ?: @"").length; if (c / 4 > 20 && num(u[@"output_tokens"]) < (long long)(c / 16)) { NSMutableDictionary *d = [u mutableCopy]; d[@"output_tokens"] = @(c / 4); u = d; _rough = YES; } }
        [self count:u for:str(g[@"id"])]; NSDate *d = stamp(m[@"timestamp"]); if (d) _to = d; } }
    else if ([t isEqual:@"user"]) { NSDictionary *r = m[@"tool_use_result"] ?: m[@"toolUseResult"]; if (IS(r, NSDictionary) && str(r[@"agentId"]) && num(r[@"totalTokens"])) { _agents++; _agentTokens += num(r[@"totalTokens"]); } if (!_from) _from = stamp(m[@"timestamp"]); }
}
- (void)endTurn:(double)s at:(NSDate *)end {
    [self closeReply]; long long out = 0, think = 0, fresh = 0, cached = 0, calls = 0;
    for (NSDictionary *u in _usage.allValues) { calls++; out += num(u[@"output_tokens"]); fresh += num(u[@"input_tokens"]) + num(u[@"cache_creation_input_tokens"]); cached += num(u[@"cache_read_input_tokens"]); if (IS(u[@"output_tokens_details"], NSDictionary)) think += num(u[@"output_tokens_details"][@"thinking_tokens"]); }
    if (s < 0) s = _from && _to ? [_to timeIntervalSinceDate:_from] : 0; end = end ?: _to; if (out) { NSMutableDictionary *d = [@{@"seconds": @(s), @"out": @(out), @"think": @(think), @"rough": @(_rough), @"fresh": @(fresh), @"cached": @(cached), @"calls": @(calls), @"agents": @(_agents), @"agentTokens": @(_agentTokens)} mutableCopy]; if (end) d[@"end"] = end; [self add:KDKindTurn text:nil].input = d; }
    [self beginTurn];
}
- (void)setFolder:(NSString *)f { _folder = [f copy]; for (KDItem *i in _items) i.folder = _folder; }
- (KDItem *)add:(KDKind)k text:(NSString *)t { KDItem *i = [KDItem new]; i.folder = _folder; i.kind = k; i.text = t; [_items addObject:i]; return i; }
- (void)finishStreaming { if (_live) { _live.streaming = NO; [_live invalidate]; if (_live.kind == KDKindThinking && !_live.text.length) [_items removeObject:_live]; _live = nil; } }
- (void)userText:(NSString *)s uuid:(NSString *)u {
    s = strip(strip(s, @"system-reminder"), @"local-command-caveat"); NSString *cmd = tagged(s, @"command-name"), *out = tagged(s, @"local-command-stdout") ?: tagged(s, @"bash-stdout");
    if (cmd) { NSString *a = tagged(s, @"command-args"); s = a.length ? [NSString stringWithFormat:@"%@ %@", cmd, a] : cmd; }
    else if (tagged(s, @"bash-input")) s = [@"! " stringByAppendingString:tagged(s, @"bash-input")];
    else if (out) { if (out.length) [self add:KDKindNote text:out]; return; }
    s = [s stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!s.length || [s hasPrefix:@"<task-notification>"]) return;
    if (_loading) [self endTurn:-1 at:nil];   // in a saved chat, the next prompt ends the turn before it
    [self add:KDKindUser text:s].uuid = u;
}
- (BOOL)takeUser:(id)c uuid:(NSString *)u message:(NSDictionary *)m {
    if (IS(c, NSString)) { [self userText:c uuid:u]; return YES; } if (!IS(c, NSArray)) return NO;
    NSMutableArray *texts = [NSMutableArray array]; NSInteger imgs = 0;
    for (NSDictionary *b in c) {
        if (!IS(b, NSDictionary)) continue; NSString *bt = b[@"type"];
        if ([bt isEqual:@"text"] && str(b[@"text"])) [texts addObject:b[@"text"]]; else if ([bt isEqual:@"image"]) imgs++;
        else if ([bt isEqual:@"tool_result"]) {
            KDItem *i = _tools[str(b[@"tool_use_id"]) ?: @""]; if (!i) continue;
            i.result = flat(b[@"content"]); i.isError = IS(b[@"is_error"], NSNumber) && [b[@"is_error"] boolValue];
            NSDictionary *r = m[@"tool_use_result"] ?: m[@"toolUseResult"];
            if (IS(r, NSDictionary) && !i.isError && str(r[@"filePath"])) {
                NSArray *p = IS(r[@"structuredPatch"], NSArray) ? r[@"structuredPatch"] : nil;
                if (!p.count && [r[@"type"] isEqual:@"create"]) p = @[@{@"newStart": @1, @"oldStart": @0, @"lines": [KDPatchFromStrings(nil, str(r[@"content"])) firstObject][@"lines"]}];
                if (p.count) { i.patch = p; [_changes addObject:i]; }
            }
            [i invalidate];
        }
    }
    NSString *s = [texts componentsJoinedByString:@"\n"]; while (imgs-- > 0) s = [s stringByAppendingString:s.length ? @"\n[Image]" : @"[Image]"];
    if (s.length) [self userText:s uuid:u];
    return YES;
}
- (BOOL)ingest:(NSDictionary *)m {
    NSString *t = str(m[@"type"]);
    if ([m[@"isSidechain"] boolValue] || [m[@"isMeta"] boolValue] || [m[@"isCompactSummary"] boolValue]) return NO;
    NSString *parent = str(m[@"parent_tool_use_id"]); NSDictionary *msg = IS(m[@"message"], NSDictionary) ? m[@"message"] : nil;
    if (parent) {   // subagent traffic: only count its tool uses
        KDItem *p = _tools[parent]; NSInteger n = 0;
        if ([t isEqual:@"assistant"] && IS(msg[@"content"], NSArray)) for (NSDictionary *b in msg[@"content"]) if ([b[@"type"] isEqual:@"tool_use"]) n++;
        if (p && n) { p.children += n; [p invalidate]; return YES; } return NO;
    }
    BOOL prompt = _loading && [t isEqual:@"user"]; if (!prompt) [self measure:m];
    if ([t isEqual:@"stream_event"]) {
        NSDictionary *e = m[@"event"]; NSString *et = e[@"type"];
        if ([et isEqual:@"content_block_start"]) {
            NSString *bt = e[@"content_block"][@"type"]; [self finishStreaming];
            if ([bt isEqual:@"text"] || [bt isEqual:@"thinking"]) { _live = [self add:[bt isEqual:@"text"] ? KDKindText : KDKindThinking text:@""]; _live.streaming = YES; return YES; }
        } else if ([et isEqual:@"content_block_delta"] && _live) {
            NSString *d = str(e[@"delta"][@"text"]) ?: str(e[@"delta"][@"thinking"]); if (d.length) { _live.text = [_live.text stringByAppendingString:d]; [_live invalidate]; return YES; }
        } else if ([et isEqual:@"message_stop"]) { [self finishStreaming]; return YES; }
        return NO;
    }
    if ([t isEqual:@"assistant"]) {
        id content = msg[@"content"]; if (IS(content, NSString)) content = @[@{@"type": @"text", @"text": content}]; if (!IS(content, NSArray)) return NO;
        for (NSDictionary *b in content) {
            NSString *bt = b[@"type"];
            if ([bt isEqual:@"text"] || [bt isEqual:@"thinking"]) {
                NSString *x = str(b[@"text"]) ?: str(b[@"thinking"]) ?: @""; KDKind k = [bt isEqual:@"text"] ? KDKindText : KDKindThinking;
                if ([m[@"isApiErrorMessage"] boolValue] || str(m[@"error"])) k = KDKindError;
                if (_live && _live.kind == k) { _live.text = x; [self finishStreaming]; }
                else if (x.length) [self add:k text:x];
            } else if ([bt isEqual:@"tool_use"] && str(b[@"id"]) && !_tools[b[@"id"]]) {
                [self finishStreaming]; KDItem *i = [self add:KDKindTool text:nil]; i.tool = str(b[@"name"]); i.toolId = b[@"id"]; i.input = IS(b[@"input"], NSDictionary) ? b[@"input"] : @{}; _tools[i.toolId] = i;
            }
        }
        return YES;
    }
    if ([t isEqual:@"user"]) {
        id c = msg[@"content"]; NSString *u = str(m[@"uuid"]);
        BOOL r = [self takeUser:c uuid:u message:m]; if (prompt) [self measure:m]; return r;   // a saved prompt first ends the turn before it
    }
    if ([t isEqual:@"system"]) {
        NSString *st = m[@"subtype"];
        if ([st isEqual:@"compact_boundary"]) { [self add:KDKindNote text:@"✻ Conversation compacted"]; return YES; }
        if ([st isEqual:@"local_command"] && str(m[@"content"])) { [self userText:m[@"content"] uuid:nil]; return YES; }
        if ([st isEqual:@"api_retry"]) { [self add:KDKindNote text:[NSString stringWithFormat:@"API error, retrying (attempt %@)…", m[@"attempt"] ?: @"?"]]; return YES; }
        return NO;
    }
    if ([t isEqual:@"result"]) {
        [self finishStreaming]; for (KDItem *i in _items) if (i.kind == KDKindTool && !i.result) { i.result = @"Interrupted"; i.isError = YES; [i invalidate]; }
        if ([m[@"is_error"] boolValue]) { NSString *e = str(m[@"result"]) ?: ([m[@"errors"] isKindOfClass:NSArray.class] ? [m[@"errors"] componentsJoinedByString:@"\n"] : str(m[@"subtype"])); if (e.length && ![_items.lastObject.text isEqual:e]) [self add:KDKindError text:e]; }
        [self endTurn:num(m[@"duration_ms"]) / 1000.0 at:NSDate.date]; return YES;
    }
    return NO;
}
@end
