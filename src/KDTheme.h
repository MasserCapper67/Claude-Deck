#import <UIKit/UIKit.h>
#define KD_HOME @"/var/jb/var/mobile"
#define KD_CLAUDE KDClaude()
NSString *KDFirstProgram(NSArray<NSString *> *paths);   // the first one that can be run, or else the first one
NSString *KDClaude(void);                               // Claude Code: a copy in the home folder wins over an installed package
UIColor *KDHex(uint32_t rgb);
UIColor *KDBg(void), *KDPanel(void), *KDText(void), *KDDim(void), *KDOrange(void), *KDGreen(void), *KDRed(void), *KDBlue(void), *KDYellow(void), *KDLine(void), *KDSel(void);   // from the look of the open chat (KDLook.h); KDOrange is its accent, KDSel the colour of what is chosen
extern CGFloat KDFontSize;               // user adjustable
UIFont *KDMono(CGFloat size, BOOL bold);
UIFont *KDBlockFont(CGFloat size);       // Menlo: aligned block glyphs
NSAttributedString *KDStr(NSString *s, UIColor *c);
NSAttributedString *KDStrB(NSString *s, UIColor *c);
NSString *KDShortPath(NSString *p);
NSString *KDBar(double fraction, int width);
NSString *KDTokens(long long n);
NSString *KDDuration(double seconds);   // 24s, 1m 5s, 2h 3m 4s
UIButton *KDButton(NSString *title, UIColor *color, void (^action)(void));
void KDAlert(UIViewController *vc, NSString *title, NSString *msg);
void KDConfirm(UIViewController *vc, NSString *title, NSString *msg, NSString *ok, void (^yes)(void));
void KDAskName(UIViewController *vc, NSString *now, void (^suggest)(void), void (^done)(NSString *name));   // suggest may be nil
void KDToast(UIView *over, NSString *text);
UIPasteboard *KDPasteboard(void);   // tests get their own, so they leave the user's clipboard alone
void KDAsk(UIViewController *vc, NSString *title, NSString *msg, NSString *initial, void (^done)(NSString *text));
void KDStyleTable(UITableView *t);
