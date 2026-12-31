#import "KDModels.h"
/// The money left at a company that tells (DeepSeek does). It doesn't say what was paid in, so 100% is the balance after the last top-up, or what the user sets.
@interface KDCredit : NSObject
@property (readonly) NSString *currency; @property (readonly) double left, full, granted, percent; @property (readonly) BOOL enough, chosen; @property (readonly) NSDate *since;   // enough: for requests; chosen: the user set 100%; since: when 100% was
+ (KDProvider *)provider;                                 // the one that tells; nil if none is set up
+ (void)load:(KDProvider *)p done:(void (^)(NSArray<KDCredit *> *all, NSString *problem))done;   // one for each currency
- (BOOL)setFull:(double)amount;                           // NO if it is less than what is left
- (NSString *)money:(double)amount;
@end
#define KDTopUp @"https://platform.deepseek.com/top_up"
