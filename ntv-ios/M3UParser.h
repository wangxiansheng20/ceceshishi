#import <Foundation/Foundation.h>

@interface NTVChannel : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *group;
@property (nonatomic, copy) NSString *url;
@property (nonatomic, assign) BOOL webview;
@end

@interface M3UParser : NSObject
+ (NSArray<NTVChannel *> *)parseString:(NSString *)text;
+ (NSArray<NTVChannel *> *)parseFileURL:(NSURL *)url;
@end
