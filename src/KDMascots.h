#import <UIKit/UIKit.h>
/// The mascots of the other companies, drawn for this app. Clawd himself is in KDClawd.m.
@interface KDMascots : NSObject
+ (NSArray<NSString *> *)names;
+ (NSArray<NSString *> *)poseNames;                  // for tests
+ (NSArray *)entranceOf:(NSString *)name; + (NSArray *)idleOf:(NSString *)name; + (NSArray *)tapOf:(NSString *)name;   // steps: @[pose, cells right, ticks, pixels down]
+ (void)drawPose:(NSArray<NSString *> *)rows at:(CGPoint)p pixel:(CGFloat)u skin:(UIColor *)c;
@end
NSArray<NSString *> *KDPose(NSString *name);         // the name of a mascot is its resting pose
