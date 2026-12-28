#import <UIKit/UIKit.h>
/// Header of a chat: Clawd with Claude Code's own startup animations, plus three lines of text.
/// Frames were recorded from the terminal interface of Claude Code 2.1.358.
@interface KDClawdHeader : UIView
@property (copy, nonatomic) NSString *text;      // up to three lines
- (void)hop;
+ (NSArray<NSArray<NSString *> *> *)poses;       // for tests: every pose, three rows of nine cells
+ (void)drawPose:(NSArray<NSString *> *)rows at:(CGPoint)p cell:(CGFloat)w; // a cell is w wide and 2w high
+ (BOOL)snow; + (void)setSnow:(BOOL)on;
@end
