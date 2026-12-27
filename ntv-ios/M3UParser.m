#import "M3UParser.h"

@implementation NTVChannel
@end

@implementation M3UParser

+ (NSArray<NTVChannel *> *)parseString:(NSString *)text {
    NSMutableArray<NTVChannel *> *result = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    NSString *pendingName = @"";
    NSString *pendingGroup = @"";
    for (NSString *raw in [text componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]]) {
        NSString *line = [raw stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (line.length == 0 || [line hasPrefix:@"#EXTM3U"]) continue;
        if ([line hasPrefix:@"#EXTINF"]) {
            NSRange g = [line rangeOfString:@"group-title=\""];
            if (g.location != NSNotFound) {
                NSRange start = NSMakeRange(g.location + g.length, line.length - g.location - g.length);
                NSRange end = [line rangeOfString:@"\"" options:0 range:start];
                pendingGroup = end.location == NSNotFound ? @"" : [line substringWithRange:NSMakeRange(start.location, end.location - start.location)];
            } else {
                pendingGroup = @"默认分组";
            }
            NSRange comma = [line rangeOfString:@"," options:NSBackwardsSearch];
            pendingName = comma.location == NSNotFound ? @"" : [[line substringFromIndex:comma.location + 1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            continue;
        }
        if ([line hasPrefix:@"#"]) continue;
        BOOL isWeb = [line hasPrefix:@"webview://"];
        if (!isWeb && ![line hasPrefix:@"http://"] && ![line hasPrefix:@"https://"]) {
            pendingName = @""; pendingGroup = @""; continue;
        }
        if ([seen containsObject:line]) { pendingName = @""; pendingGroup = @""; continue; }
        [seen addObject:line];
        NTVChannel *ch = [[NTVChannel alloc] init];
        ch.name = pendingName.length ? pendingName : line.lastPathComponent;
        ch.group = pendingGroup.length ? pendingGroup : @"默认分组";
        ch.url = line;
        ch.webview = isWeb;
        [result addObject:ch];
        pendingName = @""; pendingGroup = @"";
    }
    return result;
}

+ (NSArray<NTVChannel *> *)parseFileURL:(NSURL *)url {
    NSString *text = [NSString stringWithContentsOfURL:url encoding:NSUTF8StringEncoding error:nil];
    if (!text) text = [NSString stringWithContentsOfURL:url encoding:NSISOLatin1StringEncoding error:nil];
    return text ? [self parseString:text] : @[];
}

@end
