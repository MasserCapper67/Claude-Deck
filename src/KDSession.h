#import <Foundation/Foundation.h>
@class KDSession;
@protocol KDSessionDelegate <NSObject>
- (void)session:(KDSession *)s message:(NSDictionary *)m;         // every stream message
- (void)session:(KDSession *)s request:(NSDictionary *)r id:(NSString *)rid; // can_use_tool etc.
- (void)session:(KDSession *)s cancelledRequest:(NSString *)rid;
- (void)sessionReady:(KDSession *)s;
- (void)session:(KDSession *)s exited:(int)code error:(NSString *)err;
@end
/// One long-lived `claude -p` process speaking stream-json. All calls and callbacks on the main thread.
@interface KDSession : NSObject
@property (weak) id<KDSessionDelegate> delegate;
@property (copy) NSString *cwd, *sessionId, *model, *effort, *mode;
@property BOOL resume, fork, allowBypass, ultracode;   // ultracode lasts for this chat only
- (NSDictionary *)effortSettings;
@property (copy) NSString *why;            // why it can't run now, for screens that ask it something
@property (readonly) BOOL running;
@property (readonly) NSDictionary *info;  // initialize response: commands, models, agents
- (void)start;
- (void)stop;
- (NSString *)sendContent:(id)content;    // string or content blocks; returns the message uuid
- (void)control:(NSDictionary *)request done:(void (^)(NSDictionary *resp, NSString *error))done;
- (void)answer:(NSString *)rid response:(NSDictionary *)resp;
@end
