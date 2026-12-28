#import <UIKit/UIKit.h>
/// Inline retro box for permission requests, questions and plan approval.
@interface KDPrompt : UIView
@property (copy, readonly) NSString *requestId;
/// response is the can_use_tool reply. newMode is set when approving a plan changes the permission mode.
- (instancetype)initWithRequest:(NSDictionary *)r id:(NSString *)rid host:(UIViewController *)vc done:(void (^)(NSDictionary *response, NSString *newMode))done;
@end
