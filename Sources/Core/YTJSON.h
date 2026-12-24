#import <Foundation/Foundation.h>

/// Careful access to YouTube's JSON, where anything may be missing or of another type.

/// An error with a message for the user.
NSError *YTError(NSString *message);

/// The JSON object in `data`. Nil, with an error, if there is none.
NSDictionary *YTJSONObject(NSData *data, NSError **error);

/// The value at a dotted path of keys. Nil unless it is there and of class `type`.
id YTValueAt(id json, NSString *path, Class type);

/// Text at a dotted path, in either of YouTube's forms: a list of runs, or simple text.
NSString *YTTextAt(id json, NSString *path);
