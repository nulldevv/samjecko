#import <Foundation/Foundation.h>

// Our bounded protobuf codec for the checked-in public Steam wire layouts.
NSData *STProtoEncode(NSString *name, NSDictionary *value);
NSDictionary *STProtoDecode(NSString *name, NSData *data);
