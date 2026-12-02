#import <Foundation/Foundation.h>

@interface CGRecipe : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *category;
@property (nonatomic, copy) NSString *outputItem;
@property (nonatomic, assign) NSInteger outputCount;
@property (nonatomic, copy) NSString *ingredientsSummary;
// 9 items for 3x3 grid (index 0..8), empty string for empty slot
@property (nonatomic, strong) NSArray *grid;
@end

@interface CGMob : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *type; // Hostile, Passive, Neutral, Boss
@property (nonatomic, copy) NSString *health;
@property (nonatomic, copy) NSString *attack;
@property (nonatomic, copy) NSString *drops;
@property (nonatomic, copy) NSString *behavior;
@property (nonatomic, copy) NSString *spawnInfo;
@end

@interface CGBlockItem : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *category;
@property (nonatomic, copy) NSString *tool;
@property (nonatomic, copy) NSString *hardness;
@property (nonatomic, copy) NSString *blastResistance;
@property (nonatomic, copy) NSString *stackSize;
@property (nonatomic, copy) NSString *notes;
@end

@interface CGBrewingRecipe : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *ingredient;
@property (nonatomic, copy) NSString *basePotion;
@property (nonatomic, copy) NSString *effect;
@property (nonatomic, copy) NSString *modifier;
@end

@interface CGDatabase : NSObject

@property (nonatomic, readonly) NSArray *recipes;
@property (nonatomic, readonly) NSArray *mobs;
@property (nonatomic, readonly) NSArray *blocks;
@property (nonatomic, readonly) NSArray *brewing;

+ (instancetype)sharedDatabase;
- (NSArray *)filterRecipesWithQuery:(NSString *)query;
- (NSArray *)filterMobsWithQuery:(NSString *)query;
- (NSArray *)filterBlocksWithQuery:(NSString *)query;

@end
