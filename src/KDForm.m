#import "KDForm.h"
#import "KDTheme.h"
#import "KDLook.h"
@implementation KDForm
- (UILabel *)label:(NSString *)t color:(UIColor *)c { UILabel *l = [UILabel new]; l.text = t; l.font = KDMono(13, NO); l.textColor = c; l.numberOfLines = 0; return l; }
- (UITextField *)field:(NSString *)hint value:(NSString *)v { UITextField *f = [UITextField new]; f.font = KDMono(14, NO); f.textColor = KDText(); f.tintColor = KDOrange(); f.attributedPlaceholder = KDStr(hint, KDDim()); f.text = v; f.autocapitalizationType = UITextAutocapitalizationTypeNone; f.autocorrectionType = UITextAutocorrectionTypeNo; f.smartQuotesType = UITextSmartQuotesTypeNo; f.smartDashesType = UITextSmartDashesTypeNo; f.spellCheckingType = UITextSpellCheckingTypeNo; f.keyboardAppearance = UIKeyboardAppearanceDark; f.clearButtonMode = UITextFieldViewModeWhileEditing; f.layer.borderWidth = 1; KDBorder(f, KDLine()); f.layer.cornerRadius = 4; f.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 1)]; f.leftViewMode = UITextFieldViewModeAlways; [f.heightAnchor constraintEqualToConstant:42].active = YES; return f; }
- (UIStackView *)secret:(UITextField *)f {
    __weak UITextField *w = f; f.secureTextEntry = YES; f.textContentType = UITextContentTypeOneTimeCode; UIButton *paste = KDButton(@"paste", KDOrange(), ^{ UITextField *x = w; NSString *t = KDPasteboard().string; if (x && t.length) x.text = [t stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; }); [paste setContentCompressionResistancePriority:1000 forAxis:0]; [paste setContentHuggingPriority:1000 forAxis:0]; UIStackView *r = [[UIStackView alloc] initWithArrangedSubviews:@[f, paste]]; r.spacing = 8; return r;
}
- (void)lay:(UIStackView *)s {
    self.view.backgroundColor = KDBg();
    UIScrollView *v = [UIScrollView new]; v.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive; for (UIView *x in @[v, s]) x.translatesAutoresizingMaskIntoConstraints = NO; [self.view addSubview:v]; [v addSubview:s]; UILayoutGuide *g = self.view.safeAreaLayoutGuide, *c = v.contentLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[[v.topAnchor constraintEqualToAnchor:g.topAnchor], [v.bottomAnchor constraintEqualToAnchor:g.bottomAnchor], [v.leadingAnchor constraintEqualToAnchor:g.leadingAnchor], [v.trailingAnchor constraintEqualToAnchor:g.trailingAnchor], [s.topAnchor constraintEqualToAnchor:c.topAnchor constant:22], [s.bottomAnchor constraintEqualToAnchor:c.bottomAnchor constant:-22], [s.leadingAnchor constraintEqualToAnchor:c.leadingAnchor constant:22], [s.trailingAnchor constraintEqualToAnchor:c.trailingAnchor constant:-22], [s.widthAnchor constraintEqualToAnchor:v.frameLayoutGuide.widthAnchor constant:-44]]];
}
@end
