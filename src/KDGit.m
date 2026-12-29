#import "KDGit.h"
#import "KDTheme.h"
#import "KDProcess.h"
#import "KDModels.h"
#import <sys/stat.h>
// Why not git's own credential store: the git for rootless jailbreaks starts helpers through /bin/sh, which doesn't exist there. The program in core.askPass it starts directly.
#define DATA @"github"          // name, token, end of the token: one line each
#define ASK @"git-askpass"
static NSArray<NSString *> *lines(void) { NSArray *a = [[NSString stringWithContentsOfFile:KDPrivateFile(DATA) encoding:4 error:nil] componentsSeparatedByString:@"\n"]; return a.count > 1 && [a[0] length] && [a[1] length] ? a : nil; }
static NSString *api(void) {
#ifdef KD_TEST
    if (getenv("KD_GITHUB")) return @(getenv("KD_GITHUB"));
#endif
    return @"https://api.github.com";
}
static void run(NSString *cmd, void (^done)(int)) {
#ifdef KD_TEST
    cmd = [NSString stringWithFormat:@"export GIT_CONFIG_GLOBAL=%@; %@", KDQuote(KDPrivateFile(@"gitconfig")), cmd];   // never the user's own settings
#endif
    KDRun(cmd, KD_HOME, nil, ^(int s, NSString *o) { done(s); });
}
@implementation KDGit
+ (NSString *)login { return lines()[0]; }
+ (NSDate *)expires { NSArray *a = lines(); NSString *s = a.count > 2 ? a[2] : @""; if (s.length < 19) return nil; NSDateFormatter *f = [NSDateFormatter new]; f.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]; f.timeZone = [NSTimeZone timeZoneForSecondsFromGMT:0]; f.dateFormat = @"yyyy-MM-dd HH:mm:ss"; return [f dateFromString:[s substringToIndex:19]]; }
/// The questions have to match exactly. A name like "x@github.com'" in an address would otherwise get the token sent to another server.
+ (NSString *)script { return [NSString stringWithFormat:@"#!/var/jb/bin/sh\n# Made by Claude Deck: answers git's sign-in questions for https://github.com and nothing else.\n{ IFS= read -r user && IFS= read -r token; } < %@ || exit 1\ncase $1 in\n\"Username for 'https://github.com': \") printf '%%s\\n' \"$user\";;\n\"Password for 'https://$user@github.com': \") printf '%%s\\n' \"$token\";;\n*) exit 1;;\nesac\n", KDQuote(KDPrivateFile(DATA))]; }
+ (void)signIn:(NSString *)t done:(void (^)(NSString *))done {
    t = [t stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; if (!t.length) { done(@"The token is missing."); return; }
    if (![t rangeOfString:@"^(github_pat_\\w+|gh[a-z]_\\w+|[0-9a-f]{40})$" options:NSRegularExpressionSearch].length) { done(@"This isn't a GitHub token. They start with github_pat_ or ghp_. Your password doesn't work here; nothing was sent."); return; }
    NSMutableURLRequest *q = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:[api() stringByAppendingString:@"/user"]] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:30]; [q setValue:[@"Bearer " stringByAppendingString:t] forHTTPHeaderField:@"Authorization"]; [q setValue:@"application/vnd.github+json" forHTTPHeaderField:@"Accept"]; [q setValue:@"git-sign-in" forHTTPHeaderField:@"User-Agent"];
    NSURLSession *ses = KDPrivateSession(); [[ses dataTaskWithRequest:q completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
        NSHTTPURLResponse *h = [r isKindOfClass:NSHTTPURLResponse.class] ? (id)r : nil; NSDictionary *j = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil; NSString *p = nil, *who = [j isKindOfClass:NSDictionary.class] && [j[@"login"] isKindOfClass:NSString.class] ? j[@"login"] : nil, *scopes = [h valueForHTTPHeaderField:@"X-OAuth-Scopes"], *end = [h valueForHTTPHeaderField:@"github-authentication-token-expiration"];
        if (e) p = [@"GitHub didn't answer: " stringByAppendingString:e.localizedDescription]; else if (h.statusCode == 401) p = @"GitHub doesn't accept this token. Copy it again, or make a new one."; else if (h.statusCode != 200) p = [NSString stringWithFormat:@"GitHub answered with an error (%ld). Try again later.", (long)h.statusCode];
        else if (![who rangeOfString:@"^[A-Za-z0-9_-]+$" options:NSRegularExpressionSearch].length || !who) p = @"GitHub's answer wasn't understood."; else if (scopes.length || [t hasPrefix:@"ghp_"]) { if (![[scopes componentsSeparatedByString:@", "] containsObject:@"repo"] && ![[scopes componentsSeparatedByString:@", "] containsObject:@"public_repo"]) p = @"This token isn't allowed to push. Make one with the button above."; }
        dispatch_async(dispatch_get_main_queue(), ^{ if (p) done(p); else [self keep:who number:[j[@"id"] isKindOfClass:NSNumber.class] ? [j[@"id"] longLongValue] : 0 token:t end:end ?: @"" done:done]; }); }] resume]; [ses finishTasksAndInvalidate];
}
+ (void)keep:(NSString *)who number:(long long)n token:(NSString *)t end:(NSString *)end done:(void (^)(NSString *))done {
    NSString *ask = KDPrivateFile(ASK), *mail = n ? [NSString stringWithFormat:@"%lld+%@@users.noreply.github.com", n, who] : [who stringByAppendingString:@"@users.noreply.github.com"]; NSData *old = [NSData dataWithContentsOfFile:KDPrivateFile(DATA)];
    if (!KDWritePrivate([self.script dataUsingEncoding:4], ASK) || chmod(ask.fileSystemRepresentation, 0700) || !KDWritePrivate([[NSString stringWithFormat:@"%@\n%@\n%@\n", who, t, end] dataUsingEncoding:4], DATA)) { done(@"The token couldn't be saved."); return; }
    run([NSString stringWithFormat:@"command -v git >/dev/null || exit 7; old=$(git config --global core.askPass); [ -z \"$old\" ] || [ \"$old\" = %@ ] || exit 8; git config --global core.askPass %@ || exit 9; [ -n \"$(git config --global user.name)\" ] || git config --global user.name %@; [ -n \"$(git config --global user.email)\" ] || git config --global user.email %@; exit 0", KDQuote(ask), KDQuote(ask), KDQuote(who), KDQuote(mail)], ^(int s) {
        if (s) { if (old) KDWritePrivate(old, DATA); else unlink(KDPrivateFile(DATA).fileSystemRepresentation); } done(!s ? nil : s == 7 ? @"Git isn't installed. Install it with: sudo apt install git" : s == 8 ? @"Git already uses another program to sign in (core.askPass in ~/.gitconfig). Remove that line first." : @"Git's settings couldn't be changed (~/.gitconfig)."); });
}
+ (void)signOut:(void (^)(void))done { unlink(KDPrivateFile(DATA).fileSystemRepresentation); NSString *a = KDPrivateFile(ASK); run([NSString stringWithFormat:@"[ \"$(git config --global core.askPass)\" != %@ ] || git config --global --unset core.askPass", KDQuote(a)], ^(int s) { if (!s) unlink(a.fileSystemRepresentation); done(); }); }
@end

@implementation KDGitForm { UITextField *_key; UILabel *_msg; UIButton *_go; void (^_done)(void); }
- (instancetype)initDone:(void (^)(void))d { if ((self = [super init])) { _done = [d copy]; self.modalPresentationStyle = UIModalPresentationFormSheet; _open = ^(NSString *u) { [UIApplication.sharedApplication openURL:[NSURL URLWithString:u] options:@{} completionHandler:nil]; }; } return self; }
- (void)viewDidLoad {
    [super viewDidLoad]; __weak typeof(self) w = self; UIStackView *s = [UIStackView new]; s.axis = UILayoutConstraintAxisVertical; s.spacing = 8; UILabel *t = [self label:@"✻ Sign in to GitHub" color:KDOrange()]; t.font = KDMono(17, YES); [s addArrangedSubview:t]; [s setCustomSpacing:14 afterView:t];
    UILabel *a = [self label:@"Then git can push from the terminal without asking. GitHub wants a token for this instead of your password." color:KDText()]; [s addArrangedSubview:a]; [s setCustomSpacing:16 afterView:a];
    [s addArrangedSubview:[self label:@"1. Make a token" color:KDOrange()]]; [s addArrangedSubview:[self label:@"The page opens with the permissions filled in. Under “Repository access”, choose the repositories you want to push to. Then tap “Generate token” and copy it." color:KDText()]]; UIStackView *o = [[UIStackView alloc] initWithArrangedSubviews:@[KDButton(@"Open GitHub", KDBlue(), ^{ typeof(self) x = w; if (x) x->_open(KDGitTokens @"/new?name=Claude+Deck&description=Push+from+the+terminal+on+my+iPad&expires_in=90&contents=write&workflows=write"); }), [UIView new]]]; [s addArrangedSubview:o]; [s setCustomSpacing:16 afterView:o];
    [s addArrangedSubview:[self label:@"2. Paste it here" color:KDOrange()]]; _key = [self field:@"github_pat_…" value:nil]; _key.accessibilityLabel = @"GitHub token"; UIStackView *k = [self secret:_key]; [s addArrangedSubview:k]; _msg = [self label:nil color:KDRed()]; _msg.hidden = YES; [s addArrangedSubview:_msg]; [s setCustomSpacing:16 afterView:k]; [s setCustomSpacing:16 afterView:_msg];
    _go = KDButton(@"Sign in", KDGreen(), ^{ [w go]; }); UIStackView *b = [[UIStackView alloc] initWithArrangedSubviews:@[_go, [UIView new], KDButton(@"Cancel", KDDim(), ^{ [w dismissViewControllerAnimated:YES completion:nil]; })]]; [s addArrangedSubview:b]; [s setCustomSpacing:18 afterView:b];
    [s addArrangedSubview:[self label:@"· The token is stored on this iPad only, in a file that other users and normal apps can't read. It is sent to GitHub and nowhere else.\n· It works in every terminal on this iPad, and for commands that Claude runs. Claude can then push too, within your permission rules.\n· If git doesn't know your name yet, it gets your GitHub name and GitHub's private address for you, so your e-mail stays hidden." color:KDDim()]]; [self lay:s];
}
- (void)say:(NSString *)t color:(UIColor *)c { _msg.text = t; _msg.textColor = c; _msg.hidden = !t; }
- (void)go {
    [self say:@"✻ Asking GitHub…" color:KDDim()]; _go.enabled = NO; __weak typeof(self) w = self;
    [KDGit signIn:_key.text done:^(NSString *p) { typeof(self) s = w; if (!s) return; s->_go.enabled = YES; if (p) { [s say:p color:KDRed()]; return; } [s say:nil color:nil]; s->_key.text = nil; [s.view endEditing:YES]; void (^d)(void) = s->_done; if (s.presentingViewController) [s dismissViewControllerAnimated:YES completion:d]; else if (d) d(); }];
}
@end
