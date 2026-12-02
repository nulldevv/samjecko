// WPTrack.h - Model representing the active or selected track.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

@interface WPTrack : NSObject

@property (nonatomic, copy) NSString *artist;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *album;
@property (nonatomic, copy) NSString *year;
@property (nonatomic, copy) NSString *genre;
@property (nonatomic, copy) NSString *path;
@property (nonatomic, assign) NSInteger rating; // 0 to 5
@property (nonatomic, strong) UIImage *coverImage;

+ (instancetype)trackFromDictionary:(NSDictionary *)dict;
- (void)updateWithDetailsDictionary:(NSDictionary *)dict;

@end
