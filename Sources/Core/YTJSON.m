#import "YTJSON.h"

#import "YTInnerTube.h"

NSError *YTError(NSString *message) {
    return [NSError errorWithDomain:YTInnerTubeErrorDomain code:1 userInfo:@{ NSLocalizedDescriptionKey : message }];
}

NSDictionary *YTJSONObject(NSData *data, NSError **error) {
    id json = [data length] ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
    if ([json isKindOfClass:[NSDictionary class]]) return json;
    if (error) *error = YTError(@"YouTube sent an unexpected reply");
    return nil;
}

id YTValueAt(id json, NSString *path, Class type) {
    for (NSString *key in [path componentsSeparatedByString:@"."]) {
        json = [json isKindOfClass:[NSDictionary class]] ? [json objectForKey:key] : nil;
    }
    return [json isKindOfClass:type] ? json : nil;
}

NSString *YTTextAt(id json, NSString *path) {
    NSMutableString *text = [NSMutableString string];
    for (id run in YTValueAt(json, [path stringByAppendingString:@".runs"], [NSArray class])) {
        [text appendString:YTValueAt(run, @"text", [NSString class]) ?: @""];
    }
    if ([text length]) return text;
    return YTValueAt(json, [path stringByAppendingString:@".simpleText"], [NSString class]);
}
