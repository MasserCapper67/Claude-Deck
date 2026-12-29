#import <UIKit/UIKit.h>
#define KDActKey @"KDAct"       // "copy", "term" or "file" on the text that acts as a button
#define KDCodeKey @"KDCode"     // the code it is about, on the whole line of buttons
#define KDPathKey @"KDPath"     // for "file": what to show, a full path, perhaps with :LINE
NSAttributedString *KDMarkdown(NSString *md, UIColor *base);
NSAttributedString *KDMarkdownActions(NSString *md, UIColor *base, NSString *folder);   // with buttons under code blocks and links to files; paths can start at the folder
NSString *KDFileAt(NSString *text, NSString *folder, NSInteger *line);   // the full path if the text is the path of something that exists
NSString *KDPlain(NSAttributedString *s);                             // the text without those buttons
