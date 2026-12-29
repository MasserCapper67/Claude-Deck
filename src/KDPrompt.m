#import "KDPrompt.h"
#import "KDTheme.h"
#import "KDLook.h"
#import "KDMarkdown.h"
#import "KDTranscript.h"
@implementation KDPrompt {
    NSDictionary *_req, *_input; __weak UIViewController *_vc; void (^_done)(NSDictionary *, NSString *); UIStackView *_stack; UIScrollView *_scroll;
    NSInteger _page; NSMutableDictionary *_answers; NSMutableOrderedSet *_picked; NSString *_other; UIColor *_accent; NSInteger _n;
}
- (instancetype)initWithRequest:(NSDictionary *)r id:(NSString *)rid host:(UIViewController *)vc done:(void (^)(NSDictionary *, NSString *))done {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    _req = r; _requestId = [rid copy]; _input = [r[@"input"] isKindOfClass:NSDictionary.class] ? r[@"input"] : @{}; _vc = vc; _done = [done copy]; _answers = [NSMutableDictionary dictionary]; _picked = [NSMutableOrderedSet orderedSet];
    NSString *t = r[@"tool_name"]; _accent = [t isEqual:@"ExitPlanMode"] ? KDHex(0x48968C) : KDBlue();
    self.backgroundColor = KDPanel(); KDBorder(self, _accent); self.layer.borderWidth = 1; self.layer.cornerRadius = 6;
    _scroll = [UIScrollView new]; _stack = [UIStackView new]; _stack.axis = UILayoutConstraintAxisVertical; _stack.spacing = 8; _stack.alignment = UIStackViewAlignmentFill;
    [self addSubview:_scroll]; [_scroll addSubview:_stack]; _scroll.translatesAutoresizingMaskIntoConstraints = _stack.translatesAutoresizingMaskIntoConstraints = NO;
    NSLayoutConstraint *h = [_scroll.heightAnchor constraintEqualToAnchor:_stack.heightAnchor]; h.priority = 700;
    [NSLayoutConstraint activateConstraints:@[
        [_scroll.topAnchor constraintEqualToAnchor:self.topAnchor constant:12], [_scroll.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-12],
        [_scroll.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:14], [_scroll.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-14],
        [_stack.topAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.topAnchor], [_stack.bottomAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.bottomAnchor],
        [_stack.leadingAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.leadingAnchor], [_stack.trailingAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.trailingAnchor],
        [_stack.widthAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.widthAnchor], h]];
    if ([t isEqual:@"AskUserQuestion"] && [_input[@"questions"] isKindOfClass:NSArray.class] && [_input[@"questions"] count]) [self question]; else if ([t isEqual:@"ExitPlanMode"]) [self plan]; else [self permission];
    return self;
}
- (void)label:(NSAttributedString *)s { UILabel *l = [UILabel new]; l.numberOfLines = 0; l.attributedText = s; [_stack addArrangedSubview:l]; }
- (void)option:(NSString *)t detail:(NSString *)d color:(UIColor *)c action:(void (^)(void))a {
    UIButton *b = KDButton(t, c, a); UIButtonConfiguration *cfg = b.configuration; cfg.titleAlignment = UIButtonConfigurationTitleAlignmentLeading; cfg.titleLineBreakMode = NSLineBreakByWordWrapping;
    if (d.length) { cfg.subtitle = d; cfg.subtitleLineBreakMode = NSLineBreakByWordWrapping; cfg.subtitleTextAttributesTransformer = ^NSDictionary *(NSDictionary *x) { NSMutableDictionary *m = [x mutableCopy]; m[NSFontAttributeName] = KDMono(12, NO); m[NSForegroundColorAttributeName] = KDDim(); return m; }; }
    b.configuration = cfg; b.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading; [b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES; [_stack addArrangedSubview:b];
}
- (void)finish:(NSDictionary *)r mode:(NSString *)m { if (_done) { void (^d)(NSDictionary *, NSString *) = _done; _done = nil; d(r, m); } }
- (void)allow:(NSDictionary *)input perms:(NSArray *)p mode:(NSString *)m { NSMutableDictionary *r = [@{@"behavior": @"allow", @"updatedInput": input} mutableCopy]; if (p.count) r[@"updatedPermissions"] = p; [self finish:r mode:m]; }
- (void)deny:(NSString *)msg interrupt:(BOOL)i { [self finish:@{@"behavior": @"deny", @"message": msg, @"interrupt": @(i)} mode:nil]; }
- (void)denyAsking {
    __weak typeof(self) w = self;
    KDAsk(_vc, @"Tell Claude what to do instead", @"Leave empty to just decline and stop.", @"", ^(NSString *t) {
        if (t.length) [w deny:[@"The user declined this and said: " stringByAppendingString:t] interrupt:NO]; else [w deny:@"The user declined this action." interrupt:YES]; });
}
+ (NSString *)describe:(NSArray *)sugg {
    NSMutableArray *a = [NSMutableArray array];
    for (NSDictionary *s in sugg) {
        if (![s isKindOfClass:NSDictionary.class]) continue; NSString *t = s[@"type"], *where = [s[@"destination"] isEqual:@"session"] ? @"this session" : @"always";
        if ([t isEqual:@"setMode"]) [a addObject:[NSString stringWithFormat:@"switch to %@ mode (%@)", s[@"mode"], where]];
        else if ([t isEqual:@"addDirectories"]) [a addObject:[NSString stringWithFormat:@"allow access to %@ (%@)", [s[@"directories"] componentsJoinedByString:@", "], where]];
        else { NSMutableArray *r = [NSMutableArray array]; for (NSDictionary *x in s[@"rules"]) [r addObject:x[@"ruleContent"] ? [NSString stringWithFormat:@"%@(%@)", x[@"toolName"], x[@"ruleContent"]] : x[@"toolName"] ?: @"?"]; [a addObject:[NSString stringWithFormat:@"%@ %@ (%@)", s[@"behavior"] ?: @"allow", [r componentsJoinedByString:@", "], where]]; }
    }
    return [a componentsJoinedByString:@"; "];
}
- (void)permission {
    NSString *t = _req[@"tool_name"]; NSDictionary *names = @{@"Bash": @"Bash command", @"Edit": @"Edit file", @"Write": @"Write file", @"WebFetch": @"Fetch web page"};
    [self label:KDStrB(names[t] ?: _req[@"display_name"] ?: t, _accent)];
    if ([_input[@"command"] isKindOfClass:NSString.class]) { [self label:KDStr(_input[@"command"], KDText())]; if (_input[@"description"]) [self label:KDStr([_input[@"description"] description], KDDim())]; }
    else if (_input[@"old_string"] || ([t isEqual:@"Write"] && [_input[@"content"] isKindOfClass:NSString.class])) {
        [self label:KDStr(KDShortPath(_input[@"file_path"]), KDDim())]; [self label:KDDiff(KDPatchFromStrings(_input[@"old_string"], _input[@"new_string"] ?: _input[@"content"]), 400)];
    } else { NSData *d = [NSJSONSerialization dataWithJSONObject:_input options:NSJSONWritingPrettyPrinted | NSJSONWritingWithoutEscapingSlashes error:nil]; [self label:KDStr([[NSString alloc] initWithData:d encoding:4], KDDim())]; }
    if ([_req[@"decision_reason"] isKindOfClass:NSString.class]) [self label:KDStr(_req[@"decision_reason"], KDYellow())];
    [self label:KDStr(@"Do you want to proceed?", KDText())];
    __weak typeof(self) w = self; NSDictionary *in = _input; NSArray *sg = [_req[@"permission_suggestions"] isKindOfClass:NSArray.class] ? _req[@"permission_suggestions"] : nil;
    [self option:@"1. Yes" detail:nil color:KDGreen() action:^{ [w allow:in perms:nil mode:nil]; }];
    if (sg.count) [self option:@"2. Yes, and don't ask again" detail:[KDPrompt describe:sg] color:KDText() action:^{ [w allow:in perms:sg mode:nil]; }];
    [self option:sg.count ? @"3. No, and tell Claude what to do" : @"2. No, and tell Claude what to do" detail:nil color:KDRed() action:^{ [w denyAsking]; }];
}
- (void)plan {
    [self label:KDStrB(@"Ready to code?", _accent)]; [self label:KDMarkdown([_input[@"plan"] isKindOfClass:NSString.class] ? _input[@"plan"] : @"Claude has finished planning.", KDText())];
    __weak typeof(self) w = self; NSDictionary *in = _input;
    [self option:@"1. Yes, and auto-accept edits" detail:nil color:KDGreen() action:^{ [w allow:in perms:nil mode:@"acceptEdits"]; }];
    [self option:@"2. Yes, and approve edits manually" detail:nil color:KDText() action:^{ [w allow:in perms:nil mode:@"default"]; }];
    [self option:@"3. No, keep planning" detail:nil color:KDRed() action:^{ [w denyAsking]; }];
}
- (void)question {
    for (UIView *v in _stack.arrangedSubviews) [v removeFromSuperview];
    NSArray *qs = _input[@"questions"]; NSDictionary *q = qs[_page]; BOOL multi = [q[@"multiSelect"] boolValue]; NSString *qt = [q[@"question"] description];
    [self label:KDStrB([NSString stringWithFormat:@"☐ %@%@", q[@"header"] ?: @"Question", qs.count > 1 ? [NSString stringWithFormat:@"  (%ld of %lu)", (long)_page + 1, (unsigned long)qs.count] : @""], _accent)]; [self label:KDStrB(qt, KDText())];
    __weak typeof(self) w = self; NSInteger i = 1;
    for (NSDictionary *o in q[@"options"]) {
        NSString *l = [o[@"label"] description]; BOOL on = [_picked containsObject:l];
        [self option:multi ? [NSString stringWithFormat:@"[%@] %@", on ? @"✔︎" : @" ", l] : [NSString stringWithFormat:@"%ld. %@", (long)i, l] detail:[o[@"description"] description] color:on ? KDGreen() : KDText() action:^{ [w pick:l multi:multi]; }]; i++;
    }
    [self option:_other ? [@"[✔︎] " stringByAppendingString:_other] : @"Type something else…" detail:nil color:_other ? KDGreen() : KDDim() action:^{ [w other:multi title:qt]; }];
    if (multi) [self option:@"Submit" detail:nil color:KDOrange() action:^{ [w submit]; }];
    [self option:@"Cancel" detail:nil color:KDRed() action:^{ [w deny:@"The user declined to answer the questions." interrupt:YES]; }];
}
- (void)pick:(NSString *)l multi:(BOOL)m { if ([_picked containsObject:l]) [_picked removeObject:l]; else [_picked addObject:l]; if (m) [self question]; else [self submit]; }
- (void)other:(BOOL)m title:(NSString *)t { __weak typeof(self) w = self; KDAsk(_vc, t, nil, _other ?: @"", ^(NSString *x) { typeof(self) s = w; if (!s) return; s->_other = x.length ? x : nil; if (m) [s question]; else if (x.length) [s submit]; }); }
- (void)submit {
    NSMutableArray *a = [_picked.array mutableCopy]; if (_other) [a addObject:_other]; if (!a.count) { KDAlert(_vc, @"Pick at least one option", nil); return; }
    NSArray *qs = _input[@"questions"]; _answers[[qs[_page][@"question"] description]] = [a componentsJoinedByString:@", "]; [_picked removeAllObjects]; _other = nil;
    if (++_page < (NSInteger)qs.count) { [self question]; return; }
    NSMutableDictionary *in = [_input mutableCopy]; in[@"answers"] = _answers; [self allow:in perms:nil mode:nil];
}
@end
