#import <UIKit/UIKit.h>
/// Local totals for the Stats page. Counts each message id once, like Claude Code does.
@interface KDStats : NSObject
@property NSDictionary<NSString *, NSNumber *> *days;     // yyyy-MM-dd -> tokens
@property NSArray<NSDictionary *> *rows;                  // {day, model, session, in, out, read, write}
+ (KDStats *)load:(NSString *)projectsDir;                // synchronous, any thread
@end
/// Claude Code's /usage, /context and /stats screens.
@interface KDUsageVC : UIViewController
@property (nonatomic) NSInteger page;                     // 0 usage, 1 context, 2 stats
@property NSDictionary *usage, *context; @property KDStats *stats;
- (void)redraw;
- (void)load;
@end
