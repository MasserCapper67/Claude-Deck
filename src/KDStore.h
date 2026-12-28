#import <Foundation/Foundation.h>
#import "KDTranscript.h"
@interface KDSaved : NSObject
@property (copy) NSString *sessionId, *title, *cwd, *path;
@property NSDate *date;
@property NSSet<NSString *> *forks;              // the chats it was copied from, all the way back
@property (copy) NSArray<KDSaved *> *copies;     // older copies of the same chat, set by group:
@property BOOL background;                       // Claude still works on it, though the app that started it is gone
@end
/// Who has a saved chat open. "Leftover" processes were started by an app that is gone: nobody can talk to them any more.
typedef NS_ENUM(NSInteger, KDHold) { KDHoldNone, KDHoldLeftover, KDHoldWorking, KDHoldElsewhere };
@interface KDStore : NSObject
+ (KDHold)holdOn:(NSString *)sessionId excluding:(NSSet<NSString *> *)mine pids:(NSArray<NSNumber *> **)pids;  // pids: leftovers only
+ (void)end:(NSArray<NSNumber *> *)pids done:(void (^)(BOOL ok))done;    // politely, then by force
+ (void)sweep:(BOOL (^)(pid_t pid))only;                                 // ends leftovers that hang or have nothing to do
+ (NSArray<KDSaved *> *)group:(NSArray<KDSaved *> *)all;                 // one row per chat, the newest copy; expects newest first
+ (void)keepApart:(NSString *)sessionId;                                 // a copy the user asked for gets its own row
+ (void)list:(void (^)(NSArray<KDSaved *> *))done;
+ (NSArray<KDSaved *> *)scan;                    // synchronous, any thread
+ (NSString *)cleanName:(NSString *)n;           // one line, no more than 200 characters
+ (NSString *)pathFor:(NSString *)sessionId;     // nil if nothing is saved yet
+ (void)rename:(NSString *)sessionId to:(NSString *)name done:(void (^)(NSString *error))done;  // for a chat this app isn't running
+ (KDTranscript *)loadPath:(NSString *)path;     // synchronous, any thread
@end
