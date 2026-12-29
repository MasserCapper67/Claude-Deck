#import <UIKit/UIKit.h>
#import "KDLook.h"
/// Header of a chat: the mascot of the company behind the model, plus three lines of text. Clawd has Claude Code's own startup animations; the others are in KDMascots.
/// Frames were recorded from the terminal interface of Claude Code 2.1.358.
@interface KDClawdHeader : UIView
@property (copy, nonatomic) NSString *text;      // up to three lines
@property (nonatomic) KDLook *look;             // whose mascot; Claude's at first
- (void)hop;
+ (NSArray<NSArray<NSString *> *> *)poses;       // for tests: every pose, three rows of nine cells
+ (void)drawPose:(NSArray<NSString *> *)rows at:(CGPoint)p cell:(CGFloat)w; // a cell is w wide and 2w high
+ (BOOL)snow; + (void)setSnow:(BOOL)on;
@end
