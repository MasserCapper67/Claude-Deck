#import "KDCredit.h"
#define KEPT @"credit"          // currency -> {left, full, since, chosen}
static NSDictionary *kept(NSString *c) { NSDictionary *d = [NSUserDefaults.standardUserDefaults dictionaryForKey:KEPT][c]; return [d isKindOfClass:NSDictionary.class] ? d : nil; }
@implementation KDCredit
+ (KDProvider *)provider {
    for (KDProvider *p in KDModels.providers) { if (!p.key.length) continue; NSURLComponents *u = [NSURLComponents componentsWithString:p.url]; NSString *h = u.host.lowercaseString;
#ifdef KD_TEST
        if (getenv("KD_CREDIT") && [h isEqual:@"127.0.0.1"] && [p.pid isEqual:@"deepseek"]) return p;
#endif
        if ([u.scheme isEqual:@"https"] && [h isEqual:@"api.deepseek.com"]) return p; } return nil;
}
+ (void)load:(KDProvider *)p done:(void (^)(NSArray<KDCredit *> *, NSString *))done {   // https://api-docs.deepseek.com/api/get-user-balance
    NSURLComponents *u = [NSURLComponents componentsWithString:p.url]; u.path = @"/user/balance"; NSMutableURLRequest *q = [NSMutableURLRequest requestWithURL:u.URL cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:20]; [q setValue:[@"Bearer " stringByAppendingString:p.key] forHTTPHeaderField:@"Authorization"]; [q setValue:@"application/json" forHTTPHeaderField:@"Accept"]; [q setValue:@"balance-check" forHTTPHeaderField:@"User-Agent"];
    NSURLSession *s = KDPrivateSession(); [[s dataTaskWithRequest:q completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
        NSInteger c = [r isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)r).statusCode : 0; NSDictionary *j = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil; NSArray *a = [j isKindOfClass:NSDictionary.class] && [j[@"balance_infos"] isKindOfClass:NSArray.class] ? j[@"balance_infos"] : nil;
        NSString *bad = e ? e.localizedDescription : c == 401 ? @"the key isn't accepted. Change it in the Control panel" : c != 200 ? [NSString stringWithFormat:@"error %ld", (long)c] : !a.count ? @"the answer wasn't understood" : nil;
        dispatch_async(dispatch_get_main_queue(), ^{ if (bad) { done(nil, bad); return; } NSMutableArray<KDCredit *> *o = [NSMutableArray array];
            for (NSDictionary *x in a) { if (![x isKindOfClass:NSDictionary.class] || ![x[@"currency"] isKindOfClass:NSString.class] || ![x[@"total_balance"] respondsToSelector:@selector(doubleValue)]) continue; KDCredit *k = [KDCredit new]; k->_currency = x[@"currency"]; k->_left = [x[@"total_balance"] doubleValue]; k->_granted = [x[@"granted_balance"] respondsToSelector:@selector(doubleValue)] ? [x[@"granted_balance"] doubleValue] : 0; k->_enough = ![j[@"is_available"] isKindOfClass:NSNumber.class] || [j[@"is_available"] boolValue]; [k remember]; [o addObject:k]; }
            NSArray *some = [o filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"left > 0 OR full > 0"]]; if (some.count) [o setArray:some]; else if (o.count) [o setArray:@[o[0]]]; done(o.count ? o : nil, o.count ? nil : @"the answer wasn't understood"); });
    }] resume]; [s finishTasksAndInvalidate];
}
- (void)remember {   // more than last time: topped up, so this is the new 100%
    NSDictionary *b = kept(_currency); BOOL more = !b || _left > [b[@"left"] doubleValue] + .004 || _left > [b[@"full"] doubleValue]; _full = more ? _left : [b[@"full"] doubleValue]; _since = more || ![b[@"since"] isKindOfClass:NSDate.class] ? NSDate.date : b[@"since"]; _chosen = !more && [b[@"chosen"] boolValue]; [self keep];
}
- (void)keep { NSUserDefaults *u = NSUserDefaults.standardUserDefaults; NSMutableDictionary *m = [[u dictionaryForKey:KEPT] mutableCopy] ?: [NSMutableDictionary dictionary]; m[_currency] = @{@"left": @(_left), @"full": @(_full), @"since": _since, @"chosen": @(_chosen)}; [u setObject:m forKey:KEPT]; }
- (BOOL)setFull:(double)a { if (!(a > 0) || a > 1e6 || a < _left - .004) return NO; _full = MAX(a, _left); _chosen = YES; _since = NSDate.date; [self keep]; return YES; }
- (double)percent { return _full > 0 ? MAX(0, MIN(100, _left / _full * 100)) : 0; }
- (NSString *)money:(double)a { NSString *n = [NSString stringWithFormat:@"%.2f", fabs(a)], *s = [_currency isEqual:@"USD"] ? @"$" : [_currency isEqual:@"CNY"] ? @"¥" : nil; return [a < 0 ? @"-" : @"" stringByAppendingString:s ? [s stringByAppendingString:n] : [NSString stringWithFormat:@"%@ %@", n, _currency]]; }
@end
