#import <UIKit/UIKit.h>
UIColor *KDEffortColor(NSString *level);
/// Text in Claude Code's colour for a level: shimmer for xhigh and ultracode, moving rainbow for max. step < 0 = no motion.
NSAttributedString *KDEffortText(NSString *text, NSString *level, UIFont *font, NSInteger step);
/// Claude Code's /effort screen: a Faster-Smarter slider, with the Ultracode switch beside it.
@interface KDEffortVC : UIViewController
- (instancetype)initWithLevels:(NSArray<NSString *> *)levels level:(NSString *)level ultracode:(BOOL)on;
@property (nonatomic, copy) NSString *level;   // nil = not known yet
@property (nonatomic) BOOL ultracode;
@property (copy) void (^onLevel)(NSString *level);   // finger lifted, label tapped or arrow key
@property (copy) void (^onUltracode)(BOOL on);
@end
