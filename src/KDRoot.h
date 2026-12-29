#import <UIKit/UIKit.h>
@class KDChatVC;
@interface KDRoot : UISplitViewController
+ (instancetype)shared;
@property (readonly) KDChatVC *chat;                 // the visible or most recent chat
@property (readonly) NSMutableArray<KDChatVC *> *chats; // chats opened in this run
- (KDChatVC *)newChat:(NSString *)cwd;
- (void)openSession:(NSString *)sid cwd:(NSString *)cwd path:(NSString *)path;
- (void)showChat:(KDChatVC *)c;
- (void)closeChat:(KDChatVC *)c;
- (void)show:(NSString *)tab;                        // chat changes files terminal control device setup
- (void)usage:(NSInteger)page;                       // 0 usage, 1 context, 2 stats
- (void)permissions:(NSInteger)page;                 // see KDPermsVC
- (void)terminal:(NSString *)command cwd:(NSString *)cwd;
- (void)typeInTerminal:(NSString *)command cwd:(NSString *)cwd;   // without running it
- (void)showFile:(NSString *)path;                   // in the Files section; a full path, perhaps with :LINE
- (void)dress;                                       // puts on the colours of the open chat, if they are new
- (void)chatChanged;                                 // refresh the sidebar
- (void)restart;                                     // quits and opens again with the same chats, in the newest version
- (BOOL)reopen;                                      // the chats from before a restart; NO if there are none
- (void)makeRoomFor:(KDChatVC *)c;                   // stops the oldest idle Claude process if too many run
@end
