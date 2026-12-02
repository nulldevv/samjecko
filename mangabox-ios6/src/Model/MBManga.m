#import "MBManga.h"
#import "NKNet.h"

@implementation MBChapter
@end

@implementation MBManga
@end

@interface MBMangaStore ()
@property (nonatomic, strong, readwrite) NSArray *featuredManga;
@end

@implementation MBMangaStore

+ (instancetype)sharedStore {
    static MBMangaStore *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[MBMangaStore alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _featuredManga = @[];
    }
    return self;
}

- (void)fetchPopularMangaWithCompletion:(void (^)(NSArray *mangaList, NSError *error))completion {
    NSString *urlStr = @"https://api.mangadex.org/manga?order%5BfollowedCount%5D=desc&limit=25&includes%5B%5D=cover_art&includes%5B%5D=author&hasAvailableChapters=true";
    [self executeMangaDexQuery:urlStr completion:^(NSArray *mangaList, NSError *error) {
        if (mangaList.count > 0) {
            self.featuredManga = mangaList;
        }
        if (completion) completion(mangaList, error);
    }];
}

- (void)searchMangaWithTitle:(NSString *)title completion:(void (^)(NSArray *mangaList, NSError *error))completion {
    NSString *trimmed = [title stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) {
        [self fetchPopularMangaWithCompletion:completion];
        return;
    }
    NSString *encoded = NKURLEncode(trimmed);
    NSString *urlStr = [NSString stringWithFormat:@"https://api.mangadex.org/manga?title=%@&limit=25&includes%%5B%%5D=cover_art&includes%%5B%%5D=author", encoded];
    [self executeMangaDexQuery:urlStr completion:completion];
}

- (void)executeMangaDexQuery:(NSString *)urlStr completion:(void (^)(NSArray *mangaList, NSError *error))completion {
    if (!completion) return;
    
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NKResponse *r = NKGet(urlStr, @{@"User-Agent": @"MangaBox/1.0 (iOS 6.1.3)"});
        NSMutableArray *results = [NSMutableArray array];
        if (r.status == 200) {
            id json = [r json];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSArray *items = json[@"data"];
                if ([items isKindOfClass:[NSArray class]]) {
                    for (NSDictionary *d in items) {
                        if (![d isKindOfClass:[NSDictionary class]]) continue;
                        NSDictionary *attrs = d[@"attributes"];
                        if (![attrs isKindOfClass:[NSDictionary class]]) continue;
                        
                        MBManga *m = [[MBManga alloc] init];
                        m.mangaId = [d[@"id"] isKindOfClass:[NSString class]] ? d[@"id"] : @"";
                        
                        NSDictionary *titleDict = attrs[@"title"];
                        if ([titleDict isKindOfClass:[NSDictionary class]]) {
                            m.title = titleDict[@"en"] ?: titleDict[@"ja-ro"] ?: [titleDict.allValues firstObject] ?: @"Untitled Manga";
                        } else {
                            m.title = @"Untitled Manga";
                        }
                        
                        NSDictionary *descDict = attrs[@"description"];
                        if ([descDict isKindOfClass:[NSDictionary class]]) {
                            m.summary = descDict[@"en"] ?: [descDict.allValues firstObject] ?: @"No description available.";
                        } else {
                            m.summary = @"No description available.";
                        }
                        
                        m.status = [attrs[@"status"] isKindOfClass:[NSString class]] ? [attrs[@"status"] capitalizedString] : @"Ongoing";
                        
                        // Parse tags for genre
                        NSMutableArray *tagNames = [NSMutableArray array];
                        NSArray *tags = attrs[@"tags"];
                        if ([tags isKindOfClass:[NSArray class]]) {
                            for (NSDictionary *tag in tags) {
                                NSString *tName = tag[@"attributes"][@"name"][@"en"];
                                if ([tName isKindOfClass:[NSString class]] && tName.length > 0) {
                                    [tagNames addObject:tName];
                                    if (tagNames.count >= 3) break;
                                }
                            }
                        }
                        m.genre = tagNames.count > 0 ? [tagNames componentsJoinedByString:@", "] : @"Manga";
                        
                        // Parse relationships for author and cover_art
                        m.author = @"MangaDex Creator";
                        NSArray *rels = d[@"relationships"];
                        if ([rels isKindOfClass:[NSArray class]]) {
                            for (NSDictionary *rel in rels) {
                                NSString *rType = rel[@"type"];
                                NSDictionary *rAttrs = rel[@"attributes"];
                                if ([rType isEqualToString:@"author"] && [rAttrs isKindOfClass:[NSDictionary class]]) {
                                    if ([rAttrs[@"name"] isKindOfClass:[NSString class]]) {
                                        m.author = rAttrs[@"name"];
                                    }
                                } else if ([rType isEqualToString:@"cover_art"] && [rAttrs isKindOfClass:[NSDictionary class]]) {
                                    NSString *fn = rAttrs[@"fileName"];
                                    if ([fn isKindOfClass:[NSString class]] && fn.length > 0 && m.mangaId.length > 0) {
                                        m.coverFileName = fn;
                                        m.coverUrl = [NSString stringWithFormat:@"https://uploads.mangadex.org/covers/%@/%@.256.jpg", m.mangaId, fn];
                                    }
                                }
                            }
                        }
                        
                        NSInteger lastCh = [attrs[@"lastChapter"] respondsToSelector:@selector(integerValue)] ? [attrs[@"lastChapter"] integerValue] : 0;
                        m.chapterCount = lastCh > 0 ? lastCh : 25;
                        m.rating = 8.9f;
                        [results addObject:m];
                    }
                }
            }
        }
        
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(results, r.error);
        });
    });
}

- (void)fetchChaptersForManga:(MBManga *)manga completion:(void (^)(NSArray *chapters, NSError *error))completion {
    if (!completion) return;
    if (!manga.mangaId.length) {
        completion(@[], nil);
        return;
    }

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        // First try English chapters with internal pages (exclude external-only links)
        NSString *urlEn = [NSString stringWithFormat:
            @"https://api.mangadex.org/manga/%@/feed?translatedLanguage%%5B%%5D=en&order%%5Bchapter%%5D=asc&limit=60&includeEmptyPages=0",
            NKURLEncode(manga.mangaId)];
        NKResponse *r = NKGet(urlEn, @{@"User-Agent": @"MangaBox/1.0 (iOS 6.1.3)"});
        NSMutableArray *chapters = [self parseChaptersResponse:r];

        if (chapters.count == 0) {
            // Fallback to any language with internal pages
            NSString *urlAny = [NSString stringWithFormat:
                @"https://api.mangadex.org/manga/%@/feed?order%%5Bchapter%%5D=asc&limit=60&includeEmptyPages=0",
                NKURLEncode(manga.mangaId)];
            r = NKGet(urlAny, @{@"User-Agent": @"MangaBox/1.0 (iOS 6.1.3)"});
            chapters = [self parseChaptersResponse:r];
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            completion(chapters, r.error);
        });
    });
}

- (NSMutableArray *)parseChaptersResponse:(NKResponse *)r {
    NSMutableArray *list = [NSMutableArray array];
    NSMutableSet *seenNumbers = [NSMutableSet set];
    if (r.status == 200) {
        id json = [r json];
        NSArray *data = [json isKindOfClass:[NSDictionary class]] ? json[@"data"] : nil;
        if ([data isKindOfClass:[NSArray class]]) {
            for (NSDictionary *d in data) {
                if (![d isKindOfClass:[NSDictionary class]]) continue;
                NSDictionary *attrs = d[@"attributes"];
                if (![attrs isKindOfClass:[NSDictionary class]]) continue;
                NSInteger pages = [attrs[@"pages"] respondsToSelector:@selector(integerValue)] ? [attrs[@"pages"] integerValue] : 0;
                id extUrl = attrs[@"externalUrl"];
                if (pages <= 0 || (extUrl && extUrl != [NSNull null])) continue;

                NSString *chNum = [attrs[@"chapter"] isKindOfClass:[NSString class]] ? attrs[@"chapter"] : [NSString stringWithFormat:@"%lu", (unsigned long)(list.count + 1)];
                if ([seenNumbers containsObject:chNum]) continue;
                [seenNumbers addObject:chNum];

                MBChapter *ch = [[MBChapter alloc] init];
                ch.chapterId = [d[@"id"] isKindOfClass:[NSString class]] ? d[@"id"] : @"";
                ch.chapterNumberString = chNum;
                ch.title = ([attrs[@"title"] isKindOfClass:[NSString class]] && [attrs[@"title"] length] > 0)
                    ? [NSString stringWithFormat:@"Ch. %@ — %@", chNum, attrs[@"title"]]
                    : [NSString stringWithFormat:@"Chapter %@", chNum];
                ch.pageCount = pages;
                ch.language = [attrs[@"translatedLanguage"] isKindOfClass:[NSString class]] ? [attrs[@"translatedLanguage"] uppercaseString] : @"EN";
                [list addObject:ch];
            }
        }
    }
    return list;
}

- (void)fetchPageURLsForChapter:(MBChapter *)chapter completion:(void (^)(NSArray *pageURLs, NSError *error))completion {
    if (!completion) return;
    if (!chapter.chapterId.length) {
        completion(@[], nil);
        return;
    }

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSString *urlStr = [NSString stringWithFormat:@"https://api.mangadex.org/at-home/server/%@", NKURLEncode(chapter.chapterId)];
        NKResponse *r = NKGet(urlStr, @{@"User-Agent": @"MangaBox/1.0 (iOS 6.1.3)"});
        NSMutableArray *urls = [NSMutableArray array];
        if (r.status == 200) {
            id json = [r json];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSString *baseUrl = json[@"baseUrl"];
                NSDictionary *chDict = json[@"chapter"];
                if ([baseUrl isKindOfClass:[NSString class]] && [chDict isKindOfClass:[NSDictionary class]]) {
                    NSString *hash = chDict[@"hash"];
                    NSArray *dataSaver = chDict[@"dataSaver"];
                    NSArray *dataFull = chDict[@"data"];
                    // Prefer data-saver on iOS 6 (faster download & lower RAM usage on iPhone 4S)
                    if ([dataSaver isKindOfClass:[NSArray class]] && dataSaver.count > 0 && [hash isKindOfClass:[NSString class]]) {
                        for (NSString *fn in dataSaver) {
                            [urls addObject:[NSString stringWithFormat:@"%@/data-saver/%@/%@", baseUrl, hash, fn]];
                        }
                    } else if ([dataFull isKindOfClass:[NSArray class]] && dataFull.count > 0 && [hash isKindOfClass:[NSString class]]) {
                        for (NSString *fn in dataFull) {
                            [urls addObject:[NSString stringWithFormat:@"%@/data/%@/%@", baseUrl, hash, fn]];
                        }
                    }
                }
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(urls, r.error);
        });
    });
}

- (NSArray *)filterWithQuery:(NSString *)query {
    if (query.length == 0) return self.featuredManga;
    NSPredicate *pred = [NSPredicate predicateWithFormat:@"title CONTAINS[cd] %@ OR author CONTAINS[cd] %@ OR genre CONTAINS[cd] %@", query, query, query];
    return [self.featuredManga filteredArrayUsingPredicate:pred];
}

@end
