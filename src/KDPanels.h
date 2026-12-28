#import <UIKit/UIKit.h>
@interface KDFilesVC : UITableViewController - (instancetype)initWithPath:(NSString *)p; @end
@interface KDEditorVC : UIViewController - (instancetype)initWithPath:(NSString *)p; - (instancetype)initWithTitle:(NSString *)t text:(NSAttributedString *)s; @end
@interface KDChangesVC : UITableViewController @end
@interface KDControlVC : UITableViewController @end
@interface KDDeviceVC : UITableViewController @end
@interface KDTerminalVC : UIViewController - (void)run:(NSString *)cmd cwd:(NSString *)cwd; - (void)insert:(NSString *)text cwd:(NSString *)cwd; - (void)shutdown; - (BOOL)working; @end
