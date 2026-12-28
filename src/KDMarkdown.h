#import <UIKit/UIKit.h>
#define KDActKey @"KDAct"       // "copy" or "term" on the text that acts as a button
#define KDCodeKey @"KDCode"     // the code it is about, on the whole line of buttons
NSAttributedString *KDMarkdown(NSString *md, UIColor *base);
NSAttributedString *KDMarkdownActions(NSString *md, UIColor *base);   // with buttons under code blocks
NSString *KDPlain(NSAttributedString *s);                             // the text without those buttons
