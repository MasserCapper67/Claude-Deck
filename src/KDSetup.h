#import <UIKit/UIKit.h>
typedef NS_ENUM(NSInteger, KDLevel) { KDLevelOK, KDLevelNote, KDLevelBad };
@interface KDCheck : NSObject
@property KDLevel level; @property (copy) NSString *title, *detail;
@end

/// What setup needs to know about this device. Tests fill it in themselves.
@interface KDDevice : NSObject
@property (copy) NSString *model, *system; @property NSInteger chip;   // 12 for A12, 15 for anything after A14, 0 if unknown
@property BOOL jailbreak; @property (copy) NSArray<NSString *> *missing; @property double freeGB;
+ (instancetype)current;
+ (NSInteger)chipFor:(uint32_t)cpuFamily;
- (NSArray<KDCheck *> *)checks;
- (BOOL)usable;                              // NO if one of the checks is bad
- (KDCheck *)verdictFor:(NSString *)package; // known problems of a package on this kind of device
@end

typedef NS_ENUM(NSInteger, KDStage) { KDStageUnknown, KDStageMissing, KDStageBroken, KDStageSignedOut, KDStageReady };
extern NSNotificationName const KDSetupChanged;
/// Finds out whether Claude Code is installed, starts, and is signed in. Main thread only.
@interface KDSetup : NSObject
+ (instancetype)shared;
@property (readonly) KDStage stage; @property (readonly) NSString *version, *problem;
@property (readonly) BOOL needed;            // whether the sidebar offers Setup
@property (nonatomic) BOOL watching;         // look again every few seconds, while the screen is visible
@property (readonly) BOOL signingIn;
- (void)begin;                               // at launch: opens the screen if something is missing
- (void)look;                                // check now
- (void)lookAgain;                           // also reads the version again
- (void)signIn;                              // in the terminal; goes to the chat once it worked
- (void)finish;                              // to the first chat
@end
@interface KDSetupVC : UIViewController @property KDDevice *device; @property (copy) void (^open)(NSString *url, void (^done)(BOOL ok)); @end
