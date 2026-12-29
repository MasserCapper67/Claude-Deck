#import "KDForm.h"
/// Signs git in to GitHub. Git asks a small script of ours (core.askPass), which answers for https://github.com only.
@interface KDGit : NSObject
+ (NSString *)login;                                      // nil when signed out
+ (NSDate *)expires;                                      // of the token, if GitHub said so
+ (void)signIn:(NSString *)token done:(void (^)(NSString *problem))done;
+ (void)signOut:(void (^)(void))done;
@end
@interface KDGitForm : KDForm
@property (copy) void (^open)(NSString *url);             // tests replace it
- (instancetype)initDone:(void (^)(void))done;
@end
#define KDGitTokens @"https://github.com/settings/personal-access-tokens"
