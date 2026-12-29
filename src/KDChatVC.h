#import <UIKit/UIKit.h>
#import "KDSession.h"
#import "KDTranscript.h"
@interface KDChatVC : UIViewController
- (instancetype)initWithCwd:(NSString *)cwd sessionId:(NSString *)sid path:(NSString *)path;
@property (readonly) KDSession *session;
@property (readonly) KDTranscript *transcript;
@property (readonly) BOOL busy, waiting, background;  // background: a process from before the app closed still works on it
@property (readonly) NSString *queued;               // sent when that is done
@property (copy) NSString *chatTitle;
@property (readonly) NSDictionary *info;             // commands, models, agents (cached from the last run)
@property NSDate *lastUsed;
@property (readonly) NSString *name;                 // set by the user or /rename; nil while the title is automatic
- (NSString *)modelName;
- (void)nameChat:(NSString *)name;
- (void)askNameFrom:(UIViewController *)vc;
@property (copy) NSString *welcome;                  // shown below the conversation once, after an update
- (NSDictionary *)state;                             // what a restart brings back; nil for an empty chat
- (void)takeState:(NSDictionary *)s;                 // before the view loads
- (void)ensureStarted;
- (void)send:(NSString *)text;
- (void)insert:(NSString *)text;                     // put text in the input box
- (void)attachPath:(NSString *)path;
- (void)setModel:(NSString *)m; - (void)setEffort:(NSString *)e; - (void)setMode:(NSString *)m;
- (void)pickModel; - (void)pickEffort; - (void)pickMode;
- (void)stopProcess;
- (void)openInTerminal:(NSString *)slashCommand;
- (void)refresh;
@end
