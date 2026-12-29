#import <UIKit/UIKit.h>
#import <UserNotifications/UserNotifications.h>
#import "KDTheme.h"
#import "KDRoot.h"
#import "KDChatVC.h"
#import "KDStore.h"
#import "KDUpdate.h"
#import "KDSetup.h"
@interface KDApp : UIResponder <UIApplicationDelegate> @property (nonatomic) UIWindow *window; @end
void KDAppearance(void) {
    UINavigationBarAppearance *a = [UINavigationBarAppearance new]; [a configureWithOpaqueBackground]; a.backgroundColor = KDPanel(); a.shadowColor = KDLine(); a.titleTextAttributes = @{NSFontAttributeName: KDMono(15, YES), NSForegroundColorAttributeName: KDText()}; UINavigationBar *n = UINavigationBar.appearance; n.standardAppearance = n.scrollEdgeAppearance = n.compactAppearance = a; n.tintColor = KDOrange();
}
@implementation KDApp
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)o {
    signal(SIGPIPE, SIG_IGN); double f = [NSUserDefaults.standardUserDefaults doubleForKey:@"font"]; if (f >= 10 && f <= 22) KDFontSize = f; KDAppearance();
    _window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds]; _window.overrideUserInterfaceStyle = UIUserInterfaceStyleDark; _window.tintColor = KDOrange(); _window.backgroundColor = KDBg(); KDRoot *r = [KDRoot new]; _window.rootViewController = r; [_window makeKeyAndVisible]; if (![r reopen] && [NSFileManager.defaultManager isExecutableFileAtPath:KD_CLAUDE]) { KDChatVC *c = [[KDChatVC alloc] initWithCwd:KD_HOME sessionId:nil path:nil]; c.welcome = KDUpdate.welcome; [r.chats addObject:c]; [r showChat:c]; } [KDSetup.shared begin]; [KDUpdate begin];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [KDStore sweep:nil]; }); [NSTimer scheduledTimerWithTimeInterval:120 repeats:YES block:^(NSTimer *t) { [KDStore sweep:nil]; }];
    [UNUserNotificationCenter.currentNotificationCenter requestAuthorizationWithOptions:UNAuthorizationOptionAlert | UNAuthorizationOptionSound completionHandler:^(BOOL g, NSError *e) {}]; return YES;
}
- (void)applicationDidBecomeActive:(UIApplication *)a { [KDUpdate look]; }
- (void)applicationDidEnterBackground:(UIApplication *)a { [KDUpdate started]; }
- (void)applicationWillTerminate:(UIApplication *)a { [KDUpdate started]; for (KDChatVC *c in KDRoot.shared.chats) [c stopProcess]; }
@end
int KDMain(int argc, char **argv);   // called by launcher/main.m
int KDMain(int argc, char **argv) { @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass(KDApp.class)); } }
