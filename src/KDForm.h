#import <UIKit/UIKit.h>
/// A sheet with text, fields and a message, for things that need a key.
@interface KDForm : UIViewController
- (UILabel *)label:(NSString *)t color:(UIColor *)c;
- (UITextField *)field:(NSString *)hint value:(NSString *)v;
- (UIStackView *)secret:(UITextField *)f;                 // hides what is typed and adds "paste"
- (void)lay:(UIStackView *)s;                             // puts it on the page
@end
