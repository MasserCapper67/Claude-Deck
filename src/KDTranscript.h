#import <UIKit/UIKit.h>
typedef NS_ENUM(NSInteger, KDKind) { KDKindBanner, KDKindUser, KDKindText, KDKindThinking, KDKindTool, KDKindNote, KDKindError, KDKindTurn };
@interface KDItem : NSObject
@property KDKind kind;
@property (copy) NSString *text, *tool, *toolId, *result, *uuid, *folder;
@property NSDictionary *input;
@property NSArray *patch;            // structuredPatch hunks
@property BOOL isError, expanded, streaming;
@property NSInteger children;
- (NSAttributedString *)render;
- (void)invalidate;
- (BOOL)expandable;
@end
NSAttributedString *KDDiff(NSArray *hunks, NSUInteger maxLines);
NSArray *KDPatchFromStrings(NSString *oldS, NSString *newS);
/// Turns stream-json messages or saved session lines into display items.
@interface KDTranscript : NSObject
@property (nonatomic, copy) NSString *folder;   // where the chat works, for paths in answers
@property (readonly) NSMutableArray<KDItem *> *items;
@property (readonly) NSMutableArray<KDItem *> *changes; // tool items that edited files
/// Returns YES if items changed.
- (BOOL)ingest:(NSDictionary *)m;
- (KDItem *)add:(KDKind)kind text:(NSString *)text;
- (void)finishStreaming;
@property (readonly) long long turnTokens;   // written by Claude since the prompt; an estimate while a reply is still coming in
@property BOOL loading;                       // reading a saved chat, where nothing marks the end of a turn
- (void)beginTurn;
- (void)endTurn:(double)seconds at:(NSDate *)end;   // adds the closing line; does nothing if no tokens were used
- (NSString *)lastText;                      // what Claude, or an error, said last
@end
