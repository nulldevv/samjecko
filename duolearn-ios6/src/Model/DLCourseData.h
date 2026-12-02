#import <Foundation/Foundation.h>
#import "DLCourse.h"

@interface DLCourseData : NSObject

+ (NSArray *)allCourses;
+ (DLCourse *)courseWithId:(NSString *)courseId;
+ (NSArray *)flashcardsForCourse:(NSString *)courseId;

@end
