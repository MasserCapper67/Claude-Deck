#import <Foundation/Foundation.h>
extern NSNotificationName const KDUpdateChanged;
/// Updates like Claude Code's: a new version is put in place while the app runs, a line under the prompt says so, /restart uses it.
@interface KDUpdate : NSObject
+ (void)begin;                       // call once at launch
+ (void)started;                     // this version works: no fallback at the next launch
+ (void)look;                        // now, instead of at the next check
+ (NSString *)version;               // of the running app
+ (NSString *)ready;                 // a newer version that /restart will use, or nil
+ (NSString *)failed;                // a newer version that couldn't start, or nil
+ (NSString *)claudeCode;            // a newer Claude Code than the installed one, or nil
+ (void)installed:(NSString *)v;     // the installed Claude Code, when it is known
+ (NSString *)notes;                 // what's new in the running version
+ (NSString *)welcome;               // those, once, in the first run of a version
+ (NSString *)resources;             // the folder this code was loaded from
/// Remembers the open chats, starts a helper that opens the app again, and quits.
+ (void)restart:(NSArray<NSDictionary *> *)chats;
+ (NSArray<NSDictionary *> *)chatsToReopen;   // once, right after a restart
@end
