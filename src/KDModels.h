#import <UIKit/UIKit.h>
#import "KDLook.h"
#import "KDForm.h"
/// Models from other companies, reached through a service that speaks Anthropic's protocol (DeepSeek and others do).
/// A model of theirs is written "other/PROVIDER/MODEL" everywhere in the app; Claude's own models have plain names.
@interface KDProvider : NSObject
@property (copy) NSString *pid, *name, *url, *key, *color;   // color: RRGGBB chosen by the user, or nil. key: only in this object and in files that only this user can read
@property (copy) NSArray<NSString *> *models;            // the first one also does the small jobs and the subagents
@property (copy) NSDictionary<NSString *, NSString *> *extra;   // more environment variables
@end
@interface KDModels : NSObject
+ (NSArray<KDProvider *> *)providers;
+ (KDProvider *)deepSeek;                                // filled in, without a key
+ (NSString *)save:(KDProvider *)p;                      // nil, or what is wrong
+ (void)remove:(NSString *)pid;
+ (BOOL)isOther:(NSString *)value;
+ (KDProvider *)providerOf:(NSString *)value;            // nil for Claude's models and for removed providers
+ (NSString *)modelOf:(NSString *)value;                 // what the service calls it; Claude's names come back unchanged
+ (NSString *)titleOf:(NSString *)value;
+ (KDLook *)lookOf:(NSString *)value;                    // colours and mascot
+ (KDLook *)lookOfName:(NSString *)name url:(NSString *)url model:(NSString *)model color:(NSString *)color;
+ (NSArray<NSArray *> *)choices;                         // @[value, title]
+ (NSString *)valueForTyped:(NSString *)name;            // for /model NAME; nil if it isn't one of these
+ (NSString *)valueForSaved:(NSString *)model;           // for the model name in a saved conversation
/// nil unless address and key are both there. Without the key, Claude Code would send the user's Claude sign-in to the address.
+ (NSDictionary<NSString *, NSString *> *)environmentOf:(NSString *)value;
+ (NSString *)terminalPrefixOf:(NSString *)value;        // "set -a; . FILE; set +a; " so the key isn't in the command
+ (NSString *)cleanURL:(NSString *)s;                    // nil if it can't be used
+ (void)check:(KDProvider *)p done:(void (^)(NSString *problem, BOOL sure))done;   // asks the first model for one word; sure: saving makes no sense
+ (NSString *)defaultModel; + (void)setDefaultModel:(NSString *)value;             // for new chats
+ (NSString *)defaultForSaved:(NSString *)path;          // a saved chat stays with the company it was with
@end
/// Add or change a provider.
@interface KDModelForm : KDForm
- (instancetype)initWith:(KDProvider *)p preset:(BOOL)preset done:(void (^)(KDProvider *saved))done;   // preset: only the key is asked
@end
// Files for keys, in ~/.config/claudedeck: only this user can read them, from the first moment
NSString *KDPrivateFile(NSString *name);
BOOL KDWritePrivate(NSData *data, NSString *name);
NSURLSession *KDPrivateSession(void);                    // a key goes to the address it is meant for: no redirects, nothing kept
