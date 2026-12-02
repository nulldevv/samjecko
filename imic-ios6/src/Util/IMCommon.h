#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

#define IM_KEY_HOST @"IM_TargetHost"
#define IM_KEY_PORT @"IM_TargetPort"
#define IM_KEY_SAMPLE_RATE @"IM_SampleRate"
#define IM_KEY_PROTOCOL @"IM_Protocol"
#define IM_KEY_BUFFER_SIZE @"IM_BufferSize"

#define IM_DEFAULT_HOST @"192.168.1.100"
#define IM_DEFAULT_PORT 54345
#define IM_DEFAULT_SAMPLE_RATE 16000
#define IM_DEFAULT_PROTOCOL @"AndroidMic UDP"
#define IM_DEFAULT_BUFFER_SIZE 1024
#define IM_HTTP_STREAM_PORT 8080

#define IMLocalizedString(key) [[NSBundle mainBundle] localizedStringForKey:(key) value:@"" table:nil]

#ifndef IM_ALIGN_RIGHT
#define IM_ALIGN_RIGHT ((NSTextAlignment)2)
#endif
#ifndef IM_ALIGN_CENTER
#define IM_ALIGN_CENTER ((NSTextAlignment)1)
#endif
