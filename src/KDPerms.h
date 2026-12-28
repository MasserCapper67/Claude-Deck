#import <UIKit/UIKit.h>
NSArray<NSArray *> *KDModes(void);                       // each: @[id, name, explanation]
UIColor *KDModeColor(NSString *mode);
NSString *KDClaudeDir(void);                             // ~/.claude
/// Small edits to Claude Code's JSON settings files. Keeps the order of keys and refuses files it cannot parse.
@interface KDSettings : NSObject
+ (NSDictionary *)read:(NSString *)path error:(NSString **)error;     // a missing file is an empty dictionary
/// ops: rule(behavior|nil, rule) dir(path, on) mode(name) auto(section, sentence, on) builtins(section, on)
+ (NSString *)edit:(NSString *)path op:(NSString *)op args:(NSArray *)args;   // returns an error or nil
@end
/// Claude Code's /permissions screen, with the mode on the first page.
@interface KDPermsVC : UIViewController
@property (nonatomic) NSInteger page;                    // 0 mode, 1 blocked, 2 allow, 3 ask, 4 deny, 5 auto mode, 6 workspace
@property NSDictionary *state;                           // from list_permission_rules
@property NSDictionary *builtins;                        // from `claude auto-mode defaults`
- (void)load;
- (void)add:(NSString *)rule behavior:(NSString *)b file:(NSString *)path;
- (void)remove:(NSString *)rule file:(NSString *)path;
- (void)addFolder:(NSString *)dir file:(NSString *)path;
@end
