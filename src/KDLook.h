#import <UIKit/UIKit.h>
/// The colours and the mascot of one company. The whole app wears the look of the chat that is open.
@interface KDLook : NSObject
@property (readonly) NSString *key, *mascot;      // mascot: clawd, whale, capybara, owl, moon, octopus, robot
@property (readonly) uint32_t skin, accent, link, bg, panel, line, sel, ink, dim, track;
+ (KDLook *)claude; + (KDLook *)named:(NSString *)key;            // deepseek, qwen, glm, kimi, openrouter; anything else is the robot
- (KDLook *)withColor:(NSString *)hex;                            // RRGGBB; the same look if it isn't a colour
+ (NSArray<NSString *> *)swatches;                                // colours to choose from
+ (KDLook *)current; + (BOOL)wear:(KDLook *)l;                    // YES if that is another one
+ (void)repaint:(UIWindow *)w;                                    // after wear:, at once
+ (void)change:(NSArray<UIWindow *> *)w;                          // after wear:, the colours move to the new ones in half a second; nothing else is animated
+ (BOOL)changing; + (void)settle;                                 // settle: goes to the end of a change
@end
extern NSNotificationName const KDLookChanged;
typedef enum { KDInkBg, KDInkPanel, KDInkText, KDInkDim, KDInkAccent, KDInkLink, KDInkLine, KDInkSel, KDInkTrack, KDInkCount } KDInk;
UIColor *KDInkColor(KDInk i);                                     // resolved when drawn, so finished text changes with the look
UIColor *KDClaudeOr(uint32_t claude);                             // this one in Claude's look, otherwise the accent
void KDBorder(UIView *v, UIColor *c);                             // a border that follows the look
void KDBorders(UIView *v);                                        // draws all borders below v again
