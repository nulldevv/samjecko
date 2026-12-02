#import <Foundation/Foundation.h>

@interface MBChapter : NSObject
@property (nonatomic, copy) NSString *chapterId;
@property (nonatomic, copy) NSString *chapterNumberString;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, assign) NSInteger pageCount;
@property (nonatomic, copy) NSString *language;
@end

@interface MBManga : NSObject

@property (nonatomic, copy) NSString *mangaId;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *author;
@property (nonatomic, copy) NSString *genre;
@property (nonatomic, copy) NSString *summary;
@property (nonatomic, assign) NSInteger chapterCount;
@property (nonatomic, assign) float rating;
@property (nonatomic, copy) NSString *status;
@property (nonatomic, copy) NSString *coverFileName;
@property (nonatomic, copy) NSString *coverUrl;

@end

@interface MBMangaStore : NSObject

@property (nonatomic, strong, readonly) NSArray *featuredManga;

+ (instancetype)sharedStore;

- (void)searchMangaWithTitle:(NSString *)title completion:(void (^)(NSArray *mangaList, NSError *error))completion;
- (void)fetchPopularMangaWithCompletion:(void (^)(NSArray *mangaList, NSError *error))completion;
- (void)fetchChaptersForManga:(MBManga *)manga completion:(void (^)(NSArray *chapters, NSError *error))completion;
- (void)fetchPageURLsForChapter:(MBChapter *)chapter completion:(void (^)(NSArray *pageURLs, NSError *error))completion;
- (NSArray *)filterWithQuery:(NSString *)query;

@end
