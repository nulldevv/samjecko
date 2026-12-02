#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, AUAccountType) {
    AUAccountTypeTOTP = 0,
    AUAccountTypeHOTP = 1
};

typedef NS_ENUM(NSInteger, AUAlgorithm) {
    AUAlgorithmSHA1 = 0,
    AUAlgorithmSHA256 = 1,
    AUAlgorithmSHA512 = 2,
    AUAlgorithmMD5 = 3
};

@interface AUAccount : NSObject <NSCopying>

@property (nonatomic, copy) NSString *uniqueId;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *issuer;
@property (nonatomic, copy) NSString *secret; // Base32 representation
@property (nonatomic, assign) AUAccountType type;
@property (nonatomic, assign) AUAlgorithm algorithm;
@property (nonatomic, assign) NSUInteger digits; // 6 or 8
@property (nonatomic, assign) NSUInteger period; // default 30
@property (nonatomic, assign) uint64_t counter; // for HOTP
@property (nonatomic, strong) NSDate *createdAt;

// Cached last code generated for HOTP
@property (nonatomic, copy) NSString *lastHOTPCode;

+ (instancetype)accountWithSecret:(NSString *)secret
                             name:(NSString *)name
                           issuer:(NSString *)issuer;

- (instancetype)initWithDictionary:(NSDictionary *)dict;
- (NSDictionary *)dictionaryRepresentation;

// Secret raw data (decoded from Base32 secret)
- (NSData *)secretData;

// OTP Generation
- (NSString *)codeForTimestamp:(uint64_t)timestamp;
- (NSString *)currentCodeWithOffset:(NSInteger)timeOffset;
- (NSString *)formattedCodeForTimestamp:(uint64_t)timestamp;
- (NSString *)formattedCurrentCodeWithOffset:(NSInteger)timeOffset;
- (NSString *)generateNextHOTPCode;

- (NSUInteger)remainingSecondsWithOffset:(NSInteger)timeOffset;
- (CGFloat)progressFractionWithOffset:(NSInteger)timeOffset;

- (NSString *)otpauthURLString;
- (UIColor *)badgeColor;
- (NSString *)badgeMonogram;
- (NSString *)displayName;

@end
