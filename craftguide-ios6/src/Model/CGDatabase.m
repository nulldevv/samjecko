#import "CGDatabase.h"

@implementation CGRecipe
@end

@implementation CGMob
@end

@implementation CGBlockItem
@end

@implementation CGBrewingRecipe
@end

@interface CGDatabase ()
@property (nonatomic, strong) NSArray *recipes;
@property (nonatomic, strong) NSArray *mobs;
@property (nonatomic, strong) NSArray *blocks;
@property (nonatomic, strong) NSArray *brewing;
@end

@implementation CGDatabase

+ (instancetype)sharedDatabase {
    static CGDatabase *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[CGDatabase alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [self loadRecipes];
        [self loadMobs];
        [self loadBlocks];
        [self loadBrewing];
    }
    return self;
}

- (CGRecipe *)makeRecipe:(NSString *)name
                     cat:(NSString *)cat
                     out:(NSString *)outItem
                   count:(NSInteger)count
                 summary:(NSString *)summary
                    grid:(NSArray *)grid {
    CGRecipe *r = [[CGRecipe alloc] init];
    r.name = name;
    r.category = cat;
    r.outputItem = outItem;
    r.outputCount = count;
    r.ingredientsSummary = summary;
    r.grid = grid;
    return r;
}

- (void)loadRecipes {
    NSMutableArray *arr = [NSMutableArray array];
    
    // Tools
    [arr addObject:[self makeRecipe:@"Wooden Pickaxe" cat:@"Tools" out:@"Wooden Pickaxe" count:1 summary:@"3 Wood Planks, 2 Sticks"
                               grid:@[@"Wood", @"Wood", @"Wood", @"", @"Stick", @"", @"", @"Stick", @""]]];
    [arr addObject:[self makeRecipe:@"Stone Pickaxe" cat:@"Tools" out:@"Stone Pickaxe" count:1 summary:@"3 Cobblestone, 2 Sticks"
                               grid:@[@"Cobblestone", @"Cobblestone", @"Cobblestone", @"", @"Stick", @"", @"", @"Stick", @""]]];
    [arr addObject:[self makeRecipe:@"Iron Pickaxe" cat:@"Tools" out:@"Iron Pickaxe" count:1 summary:@"3 Iron Ingots, 2 Sticks"
                               grid:@[@"Iron Ingot", @"Iron Ingot", @"Iron Ingot", @"", @"Stick", @"", @"", @"Stick", @""]]];
    [arr addObject:[self makeRecipe:@"Diamond Pickaxe" cat:@"Tools" out:@"Diamond Pickaxe" count:1 summary:@"3 Diamonds, 2 Sticks"
                               grid:@[@"Diamond", @"Diamond", @"Diamond", @"", @"Stick", @"", @"", @"Stick", @""]]];
    [arr addObject:[self makeRecipe:@"Golden Pickaxe" cat:@"Tools" out:@"Golden Pickaxe" count:1 summary:@"3 Gold Ingots, 2 Sticks"
                               grid:@[@"Gold Ingot", @"Gold Ingot", @"Gold Ingot", @"", @"Stick", @"", @"", @"Stick", @""]]];
    [arr addObject:[self makeRecipe:@"Iron Axe" cat:@"Tools" out:@"Iron Axe" count:1 summary:@"3 Iron Ingots, 2 Sticks"
                               grid:@[@"Iron Ingot", @"Iron Ingot", @"", @"Iron Ingot", @"Stick", @"", @"", @"Stick", @""]]];
    [arr addObject:[self makeRecipe:@"Diamond Axe" cat:@"Tools" out:@"Diamond Axe" count:1 summary:@"3 Diamonds, 2 Sticks"
                               grid:@[@"Diamond", @"Diamond", @"", @"Diamond", @"Stick", @"", @"", @"Stick", @""]]];
    [arr addObject:[self makeRecipe:@"Iron Shovel" cat:@"Tools" out:@"Iron Shovel" count:1 summary:@"1 Iron Ingot, 2 Sticks"
                               grid:@[@"", @"Iron Ingot", @"", @"", @"Stick", @"", @"", @"Stick", @""]]];
    [arr addObject:[self makeRecipe:@"Diamond Shovel" cat:@"Tools" out:@"Diamond Shovel" count:1 summary:@"1 Diamond, 2 Sticks"
                               grid:@[@"", @"Diamond", @"", @"", @"Stick", @"", @"", @"Stick", @""]]];
    [arr addObject:[self makeRecipe:@"Iron Hoe" cat:@"Tools" out:@"Iron Hoe" count:1 summary:@"2 Iron Ingots, 2 Sticks"
                               grid:@[@"Iron Ingot", @"Iron Ingot", @"", @"", @"Stick", @"", @"", @"Stick", @""]]];
    [arr addObject:[self makeRecipe:@"Flint and Steel" cat:@"Tools" out:@"Flint and Steel" count:1 summary:@"1 Iron Ingot, 1 Flint"
                               grid:@[@"Iron Ingot", @"", @"", @"", @"Flint", @"", @"", @"", @""]]];
    [arr addObject:[self makeRecipe:@"Fishing Rod" cat:@"Tools" out:@"Fishing Rod" count:1 summary:@"3 Sticks, 2 Strings"
                               grid:@[@"", @"", @"Stick", @"", @"Stick", @"String", @"Stick", @"", @"String"]]];
    [arr addObject:[self makeRecipe:@"Shears" cat:@"Tools" out:@"Shears" count:1 summary:@"2 Iron Ingots"
                               grid:@[@"", @"Iron Ingot", @"", @"Iron Ingot", @"", @"", @"", @"", @""]]];
    [arr addObject:[self makeRecipe:@"Clock" cat:@"Tools" out:@"Clock" count:1 summary:@"4 Gold Ingots, 1 Redstone"
                               grid:@[@"", @"Gold Ingot", @"", @"Gold Ingot", @"Redstone", @"Gold Ingot", @"", @"Gold Ingot", @""]]];
    [arr addObject:[self makeRecipe:@"Compass" cat:@"Tools" out:@"Compass" count:1 summary:@"4 Iron Ingots, 1 Redstone"
                               grid:@[@"", @"Iron Ingot", @"", @"Iron Ingot", @"Redstone", @"Iron Ingot", @"", @"Iron Ingot", @""]]];

    // Weapons & Armor
    [arr addObject:[self makeRecipe:@"Iron Sword" cat:@"Combat" out:@"Iron Sword" count:1 summary:@"2 Iron Ingots, 1 Stick"
                               grid:@[@"", @"Iron Ingot", @"", @"", @"Iron Ingot", @"", @"", @"Stick", @""]]];
    [arr addObject:[self makeRecipe:@"Diamond Sword" cat:@"Combat" out:@"Diamond Sword" count:1 summary:@"2 Diamonds, 1 Stick"
                               grid:@[@"", @"Diamond", @"", @"", @"Diamond", @"", @"", @"Stick", @""]]];
    [arr addObject:[self makeRecipe:@"Bow" cat:@"Combat" out:@"Bow" count:1 summary:@"3 Sticks, 3 Strings"
                               grid:@[@"", @"Stick", @"String", @"Stick", @"", @"String", @"", @"Stick", @"String"]]];
    [arr addObject:[self makeRecipe:@"Arrow" cat:@"Combat" out:@"Arrow" count:4 summary:@"1 Flint, 1 Stick, 1 Feather"
                               grid:@[@"", @"Flint", @"", @"", @"Stick", @"", @"", @"Feather", @""]]];
    [arr addObject:[self makeRecipe:@"Iron Helmet" cat:@"Combat" out:@"Iron Helmet" count:1 summary:@"5 Iron Ingots"
                               grid:@[@"Iron Ingot", @"Iron Ingot", @"Iron Ingot", @"Iron Ingot", @"", @"Iron Ingot", @"", @"", @""]]];
    [arr addObject:[self makeRecipe:@"Iron Chestplate" cat:@"Combat" out:@"Iron Chestplate" count:1 summary:@"8 Iron Ingots"
                               grid:@[@"Iron Ingot", @"", @"Iron Ingot", @"Iron Ingot", @"Iron Ingot", @"Iron Ingot", @"Iron Ingot", @"Iron Ingot", @"Iron Ingot"]]];
    [arr addObject:[self makeRecipe:@"Iron Leggings" cat:@"Combat" out:@"Iron Leggings" count:1 summary:@"7 Iron Ingots"
                               grid:@[@"Iron Ingot", @"Iron Ingot", @"Iron Ingot", @"Iron Ingot", @"", @"Iron Ingot", @"Iron Ingot", @"", @"Iron Ingot"]]];
    [arr addObject:[self makeRecipe:@"Iron Boots" cat:@"Combat" out:@"Iron Boots" count:1 summary:@"4 Iron Ingots"
                               grid:@[@"Iron Ingot", @"", @"Iron Ingot", @"Iron Ingot", @"", @"Iron Ingot", @"", @"", @""]]];
    [arr addObject:[self makeRecipe:@"Diamond Chestplate" cat:@"Combat" out:@"Diamond Chestplate" count:1 summary:@"8 Diamonds"
                               grid:@[@"Diamond", @"", @"Diamond", @"Diamond", @"Diamond", @"Diamond", @"Diamond", @"Diamond", @"Diamond"]]];

    // Basics & Blocks
    [arr addObject:[self makeRecipe:@"Crafting Table" cat:@"Building" out:@"Crafting Table" count:1 summary:@"4 Wooden Planks"
                               grid:@[@"Wood", @"Wood", @"", @"Wood", @"Wood", @"", @"", @"", @""]]];
    [arr addObject:[self makeRecipe:@"Furnace" cat:@"Building" out:@"Furnace" count:1 summary:@"8 Cobblestone"
                               grid:@[@"Cobblestone", @"Cobblestone", @"Cobblestone", @"Cobblestone", @"", @"Cobblestone", @"Cobblestone", @"Cobblestone", @"Cobblestone"]]];
    [arr addObject:[self makeRecipe:@"Chest" cat:@"Building" out:@"Chest" count:1 summary:@"8 Wooden Planks"
                               grid:@[@"Wood", @"Wood", @"Wood", @"Wood", @"", @"Wood", @"Wood", @"Wood", @"Wood"]]];
    [arr addObject:[self makeRecipe:@"Torches" cat:@"Building" out:@"Torch" count:4 summary:@"1 Coal/Charcoal, 1 Stick"
                               grid:@[@"", @"Coal", @"", @"", @"Stick", @"", @"", @"", @""]]];
    [arr addObject:[self makeRecipe:@"Bed" cat:@"Building" out:@"Bed" count:1 summary:@"3 Wool, 3 Wooden Planks"
                               grid:@[@"", @"", @"", @"Wool", @"Wool", @"Wool", @"Wood", @"Wood", @"Wood"]]];
    [arr addObject:[self makeRecipe:@"Bookshelf" cat:@"Building" out:@"Bookshelf" count:1 summary:@"6 Planks, 3 Books"
                               grid:@[@"Wood", @"Wood", @"Wood", @"Book", @"Book", @"Book", @"Wood", @"Wood", @"Wood"]]];
    [arr addObject:[self makeRecipe:@"Ladder" cat:@"Building" out:@"Ladder" count:3 summary:@"7 Sticks"
                               grid:@[@"Stick", @"", @"Stick", @"Stick", @"Stick", @"Stick", @"Stick", @"", @"Stick"]]];
    [arr addObject:[self makeRecipe:@"Wooden Door" cat:@"Building" out:@"Door" count:1 summary:@"6 Wooden Planks"
                               grid:@[@"Wood", @"Wood", @"", @"Wood", @"Wood", @"", @"Wood", @"Wood", @""]]];
    [arr addObject:[self makeRecipe:@"Iron Door" cat:@"Building" out:@"Iron Door" count:1 summary:@"6 Iron Ingots"
                               grid:@[@"Iron Ingot", @"Iron Ingot", @"", @"Iron Ingot", @"Iron Ingot", @"", @"Iron Ingot", @"Iron Ingot", @""]]];
    [arr addObject:[self makeRecipe:@"Glass Pane" cat:@"Building" out:@"Glass Pane" count:16 summary:@"6 Glass Blocks"
                               grid:@[@"Glass", @"Glass", @"Glass", @"Glass", @"Glass", @"Glass", @"", @"", @""]]];
    [arr addObject:[self makeRecipe:@"Anvil" cat:@"Building" out:@"Anvil" count:1 summary:@"3 Iron Blocks, 4 Iron Ingots"
                               grid:@[@"Iron Block", @"Iron Block", @"Iron Block", @"", @"Iron Ingot", @"", @"Iron Ingot", @"Iron Ingot", @"Iron Ingot"]]];
    [arr addObject:[self makeRecipe:@"Enchantment Table" cat:@"Building" out:@"Enchantment Table" count:1 summary:@"1 Book, 2 Diamonds, 4 Obsidian"
                               grid:@[@"", @"Book", @"", @"Diamond", @"Obsidian", @"Diamond", @"Obsidian", @"Obsidian", @"Obsidian"]]];
    [arr addObject:[self makeRecipe:@"TNT" cat:@"Building" out:@"TNT" count:1 summary:@"5 Gunpowder, 4 Sand"
                               grid:@[@"Gunpowder", @"Sand", @"Gunpowder", @"Sand", @"Gunpowder", @"Sand", @"Gunpowder", @"Sand", @"Gunpowder"]]];

    // Mechanisms
    [arr addObject:[self makeRecipe:@"Piston" cat:@"Mechanisms" out:@"Piston" count:1 summary:@"3 Planks, 4 Cobblestone, 1 Iron Ingot, 1 Redstone"
                               grid:@[@"Wood", @"Wood", @"Wood", @"Cobblestone", @"Iron Ingot", @"Cobblestone", @"Cobblestone", @"Redstone", @"Cobblestone"]]];
    [arr addObject:[self makeRecipe:@"Sticky Piston" cat:@"Mechanisms" out:@"Sticky Piston" count:1 summary:@"1 Slimeball, 1 Piston"
                               grid:@[@"", @"Slimeball", @"", @"", @"Piston", @"", @"", @"", @""]]];
    [arr addObject:[self makeRecipe:@"Redstone Repeater" cat:@"Mechanisms" out:@"Repeater" count:1 summary:@"2 Redstone Torches, 1 Redstone, 3 Stone"
                               grid:@[@"Redstone Torch", @"Redstone", @"Redstone Torch", @"Stone", @"Stone", @"Stone", @"", @"", @""]]];
    [arr addObject:[self makeRecipe:@"Dispenser" cat:@"Mechanisms" out:@"Dispenser" count:1 summary:@"7 Cobblestone, 1 Bow, 1 Redstone"
                               grid:@[@"Cobblestone", @"Cobblestone", @"Cobblestone", @"Cobblestone", @"Bow", @"Cobblestone", @"Cobblestone", @"Redstone", @"Cobblestone"]]];
    [arr addObject:[self makeRecipe:@"Hopper" cat:@"Mechanisms" out:@"Hopper" count:1 summary:@"5 Iron Ingots, 1 Chest"
                               grid:@[@"Iron Ingot", @"", @"Iron Ingot", @"Iron Ingot", @"Chest", @"Iron Ingot", @"", @"Iron Ingot", @""]]];
    [arr addObject:[self makeRecipe:@"Lever" cat:@"Mechanisms" out:@"Lever" count:1 summary:@"1 Stick, 1 Cobblestone"
                               grid:@[@"", @"Stick", @"", @"", @"Cobblestone", @"", @"", @"", @""]]];

    // Food
    [arr addObject:[self makeRecipe:@"Bread" cat:@"Food" out:@"Bread" count:1 summary:@"3 Wheat"
                               grid:@[@"Wheat", @"Wheat", @"Wheat", @"", @"", @"", @"", @"", @""]]];
    [arr addObject:[self makeRecipe:@"Golden Apple" cat:@"Food" out:@"Golden Apple" count:1 summary:@"8 Gold Ingots, 1 Apple"
                               grid:@[@"Gold Ingot", @"Gold Ingot", @"Gold Ingot", @"Gold Ingot", @"Apple", @"Gold Ingot", @"Gold Ingot", @"Gold Ingot", @"Gold Ingot"]]];
    [arr addObject:[self makeRecipe:@"Cake" cat:@"Food" out:@"Cake" count:1 summary:@"3 Milk Buckets, 2 Sugar, 1 Egg, 3 Wheat"
                               grid:@[@"Milk", @"Milk", @"Milk", @"Sugar", @"Egg", @"Sugar", @"Wheat", @"Wheat", @"Wheat"]]];

    self.recipes = arr;
}

- (CGMob *)makeMob:(NSString *)name type:(NSString *)type hp:(NSString *)hp atk:(NSString *)atk drops:(NSString *)drops beh:(NSString *)beh spawn:(NSString *)spawn {
    CGMob *m = [[CGMob alloc] init];
    m.name = name;
    m.type = type;
    m.health = hp;
    m.attack = atk;
    m.drops = drops;
    m.behavior = beh;
    m.spawnInfo = spawn;
    return m;
}

- (void)loadMobs {
    NSMutableArray *arr = [NSMutableArray array];
    
    // Hostile
    [arr addObject:[self makeMob:@"Creeper" type:@"Hostile" hp:@"20 (10 Hearts)" atk:@"Up to 49 (Explosion)" drops:@"Gunpowder (0-2), Music Disc (if killed by skeleton)"
                             beh:@"Silently approaches player and detonates within 3 blocks. Afraid of Ocelots/Cats." spawn:@"Overworld, Light level 7 or less"]];
    [arr addObject:[self makeMob:@"Zombie" type:@"Hostile" hp:@"20 (10 Hearts)" atk:@"3 to 4 (Normal/Hard)" drops:@"Rotten Flesh (0-2), Rare: Iron Ingot, Carrot, Potato"
                             beh:@"Attacks players and villagers. Burns in direct sunlight unless in water or wearing helmet." spawn:@"Overworld, Light level 7 or less"]];
    [arr addObject:[self makeMob:@"Skeleton" type:@"Hostile" hp:@"20 (10 Hearts)" atk:@"2 to 6 (Bow and Arrow)" drops:@"Bones (0-2), Arrows (0-2), Rare: Bow"
                             beh:@"Shoots arrows with high accuracy. Flees wolves. Burns in daylight." spawn:@"Overworld, Light level 7 or less"]];
    [arr addObject:[self makeMob:@"Enderman" type:@"Neutral" hp:@"40 (20 Hearts)" atk:@"7 to 10 (3.5 - 5 Hearts)" drops:@"Ender Pearl (0-1)"
                             beh:@"Neutral until looked in the eyes or attacked. Teleports. Damaged by water and rain." spawn:@"Overworld, The Nether, The End"]];
    [arr addObject:[self makeMob:@"Spider" type:@"Neutral/Hostile" hp:@"16 (8 Hearts)" atk:@"2 to 3" drops:@"String (0-2), Spider Eye (0-1)"
                             beh:@"Hostile in darkness, neutral in daylight. Can climb walls and jump over obstacles." spawn:@"Overworld, Light level 7 or less"]];
    [arr addObject:[self makeMob:@"Witch" type:@"Hostile" hp:@"26 (13 Hearts)" atk:@"Splashes Potions (Poison, Slowness, Harming)" drops:@"Glass Bottles, Glowstone, Redstone, Sticks, Sugar, Spider Eyes"
                             beh:@"Throws harmful splash potions at players. Drinks healing and fire resistance potions." spawn:@"Swamp huts, light level 7 or less"]];
    [arr addObject:[self makeMob:@"Slime" type:@"Hostile" hp:@"1 to 16 (Size dependent)" atk:@"1 to 4" drops:@"Slimeballs (Tiny slimes only)"
                             beh:@"Hops toward player. Splits into smaller slimes when killed." spawn:@"Swamp biomes, underground Slime Chunks (Y<40)"]];
    [arr addObject:[self makeMob:@"Ghast" type:@"Hostile" hp:@"10 (5 Hearts)" atk:@"Explosive Fireball (9-17 damage)" drops:@"Ghast Tear (0-1), Gunpowder (0-2)"
                             beh:@"Flying nether mob. Shoots fireballs that can be deflected back with any attack." spawn:@"The Nether (wide spaces)"]];
    [arr addObject:[self makeMob:@"Blaze" type:@"Hostile" hp:@"20 (10 Hearts)" atk:@"Fire charge (5 damage + fire)" drops:@"Blaze Rod (0-1)"
                             beh:@"Hovers and shoots triple fireballs. Essential for brewing and Eyes of Ender." spawn:@"Nether Fortresses (Spawners)"]];
    [arr addObject:[self makeMob:@"Zombie Pigman" type:@"Neutral" hp:@"20 (10 Hearts)" atk:@"5 to 9 (Golden Sword)" drops:@"Rotten Flesh (0-1), Gold Nugget (0-1), Rare: Gold Ingot, Golden Sword"
                             beh:@"Peaceful until attacked. Attacking one provokes entire nearby group." spawn:@"The Nether, lightning strikes on pigs"]];

    // Passive
    [arr addObject:[self makeMob:@"Cow" type:@"Passive" hp:@"10 (5 Hearts)" atk:@"0 (Harmless)" drops:@"Raw Beef (1-3), Leather (0-2)"
                             beh:@"Can be milked with empty bucket. Bred with Wheat." spawn:@"Overworld grassy biomes"]];
    [arr addObject:[self makeMob:@"Pig" type:@"Passive" hp:@"10 (5 Hearts)" atk:@"0 (Harmless)" drops:@"Raw Porkchop (1-3)"
                             beh:@"Can be ridden with Saddle and Carrot on a Stick. Bred with Carrots." spawn:@"Overworld grassy biomes"]];
    [arr addObject:[self makeMob:@"Sheep" type:@"Passive" hp:@"8 (4 Hearts)" atk:@"0 (Harmless)" drops:@"Wool (1, or 1-3 with Shears), Raw Mutton"
                             beh:@"Eats grass to regrow wool. Can be dyed into 16 colors. Bred with Wheat." spawn:@"Overworld grassy biomes"]];
    [arr addObject:[self makeMob:@"Chicken" type:@"Passive" hp:@"4 (2 Hearts)" atk:@"0 (Harmless)" drops:@"Raw Chicken (1), Feathers (0-2), Lays Eggs"
                             beh:@"Slow falls to avoid fall damage. Lays eggs every 5-10 minutes. Bred with Seeds." spawn:@"Overworld grassy biomes"]];
    [arr addObject:[self makeMob:@"Wolf" type:@"Neutral" hp:@"8 Wild / 20 Tamed" atk:@"4 (Wild) / 5 (Tamed)" drops:@"None"
                             beh:@"Tamed with Bones. Defends owner against attacking mobs. Eats meat to heal." spawn:@"Forests and Taiga biomes"]];
    [arr addObject:[self makeMob:@"Ocelot / Cat" type:@"Passive" hp:@"10 (5 Hearts)" atk:@"0 (Attacks chickens)" drops:@"None"
                             beh:@"Tamed with raw fish into a Cat. Creepers flee from cats." spawn:@"Jungle biomes"]];
    [arr addObject:[self makeMob:@"Villager" type:@"Passive" hp:@"20 (10 Hearts)" atk:@"0" drops:@"None"
                             beh:@"Offers trades using Emeralds. Takes professions based on village workstations." spawn:@"Villages"]];
    [arr addObject:[self makeMob:@"Iron Golem" type:@"Neutral" hp:@"100 (50 Hearts)" atk:@"7 to 21 (Flings into air)" drops:@"Iron Ingots (3-5), Poppies (0-2)"
                             beh:@"Defends villagers and players from hostile mobs. Built with 4 Iron Blocks + Pumpkin." spawn:@"Villages or crafted"]];

    // Bosses
    [arr addObject:[self makeMob:@"Ender Dragon" type:@"Boss" hp:@"200 (100 Hearts)" atk:@"6 to 10 (Charge / Dragon Breath)" drops:@"Dragon Egg, 12000 XP"
                             beh:@"Healed by End Crystals on obsidian pillars. Must destroy crystals before defeating." spawn:@"The End"]];
    [arr addObject:[self makeMob:@"Wither" type:@"Boss" hp:@"300 (150 Hearts)" atk:@"Wither Skulls + Wither II effect" drops:@"Nether Star (1)"
                             beh:@"Created by placing 4 Soul Sand in T-shape with 3 Wither Skeleton Skulls on top." spawn:@"Player summoned"]];

    self.mobs = arr;
}

- (CGBlockItem *)makeBlock:(NSString *)name cat:(NSString *)cat tool:(NSString *)tool hard:(NSString *)hard blast:(NSString *)blast stack:(NSString *)stack notes:(NSString *)notes {
    CGBlockItem *b = [[CGBlockItem alloc] init];
    b.name = name;
    b.category = cat;
    b.tool = tool;
    b.hardness = hard;
    b.blastResistance = blast;
    b.stackSize = stack;
    b.notes = notes;
    return b;
}

- (void)loadBlocks {
    NSMutableArray *arr = [NSMutableArray array];
    [arr addObject:[self makeBlock:@"Stone" cat:@"Solid" tool:@"Pickaxe" hard:@"1.5" blast:@"30" stack:@"64" notes:@"Drops Cobblestone unless mined with Silk Touch."]];
    [arr addObject:[self makeBlock:@"Cobblestone" cat:@"Solid" tool:@"Pickaxe" hard:@"2.0" blast:@"30" stack:@"64" notes:@"Standard crafting building block."]];
    [arr addObject:[self makeBlock:@"Dirt" cat:@"Soil" tool:@"Shovel" hard:@"0.5" blast:@"2.5" stack:@"64" notes:@"Can grow grass when exposed to light."]];
    [arr addObject:[self makeBlock:@"Wood Planks" cat:@"Solid" tool:@"Axe" hard:@"2.0" blast:@"15" stack:@"64" notes:@"Crafted from logs (1 Log = 4 Planks). Flammable."]];
    [arr addObject:[self makeBlock:@"Obsidian" cat:@"Solid" tool:@"Diamond Pickaxe" hard:@"50.0" blast:@"6000" stack:@"64" notes:@"Created when water flows onto lava source. Immune to explosions."]];
    [arr addObject:[self makeBlock:@"Diamond Ore" cat:@"Ores" tool:@"Iron+ Pickaxe" hard:@"3.0" blast:@"15" stack:@"64" notes:@"Found below Y=16. Drops 1 Diamond."]];
    [arr addObject:[self makeBlock:@"Iron Ore" cat:@"Ores" tool:@"Stone+ Pickaxe" hard:@"3.0" blast:@"15" stack:@"64" notes:@"Found below Y=64. Smelted in furnace to Iron Ingot."]];
    [arr addObject:[self makeBlock:@"Coal Ore" cat:@"Ores" tool:@"Wooden+ Pickaxe" hard:@"3.0" blast:@"15" stack:@"64" notes:@"Abundant fuel and torch ingredient."]];
    [arr addObject:[self makeBlock:@"Redstone Ore" cat:@"Ores" tool:@"Iron+ Pickaxe" hard:@"3.0" blast:@"15" stack:@"64" notes:@"Found below Y=16. Drops 4-5 Redstone dust."]];
    [arr addObject:[self makeBlock:@"Gold Ore" cat:@"Ores" tool:@"Iron+ Pickaxe" hard:@"3.0" blast:@"15" stack:@"64" notes:@"Found below Y=32. Smelted to Gold Ingot."]];
    [arr addObject:[self makeBlock:@"Bedrock" cat:@"Unbreakable" tool:@"None" hard:@"Indestructible" blast:@"18000000" stack:@"64" notes:@"Bottom 5 layers of Overworld and Nether."]];
    [arr addObject:[self makeBlock:@"TNT" cat:@"Mechanisms" tool:@"Any" hard:@"0.0" blast:@"0" stack:@"64" notes:@"Activated by Redstone or Fire. Power: 4.0 explosion."]];
    [arr addObject:[self makeBlock:@"Bookshelf" cat:@"Utility" tool:@"Axe" hard:@"1.5" blast:@"7.5" stack:@"64" notes:@"15 required around Enchantment Table for level 30 enchantments."]];
    [arr addObject:[self makeBlock:@"Glowstone" cat:@"Light" tool:@"Any" hard:@"0.3" blast:@"1.5" stack:@"64" notes:@"Light level 15. Drops 2-4 Glowstone Dust."]];
    [arr addObject:[self makeBlock:@"Netherrack" cat:@"Solid" tool:@"Wooden+ Pickaxe" hard:@"0.4" blast:@"2" stack:@"64" notes:@"Burns indefinitely when lit on fire on top."]];
    self.blocks = arr;
}

- (CGBrewingRecipe *)makeBrew:(NSString *)name ing:(NSString *)ing base:(NSString *)base eff:(NSString *)eff mod:(NSString *)mod {
    CGBrewingRecipe *b = [[CGBrewingRecipe alloc] init];
    b.name = name;
    b.ingredient = ing;
    b.basePotion = base;
    b.effect = eff;
    b.modifier = mod;
    return b;
}

- (void)loadBrewing {
    NSMutableArray *arr = [NSMutableArray array];
    [arr addObject:[self makeBrew:@"Awkward Potion" ing:@"Nether Wart" base:@"Water Bottle" eff:@"Base for all positive potions" mod:@"None"]];
    [arr addObject:[self makeBrew:@"Potion of Healing" ing:@"Glistering Melon" base:@"Awkward Potion" eff:@"Restores 4 (Tier I) / 8 (Tier II) Health" mod:@"+Glowstone (Tier II)"]];
    [arr addObject:[self makeBrew:@"Potion of Regeneration" ing:@"Ghast Tear" base:@"Awkward Potion" eff:@"Regenerates HP over time" mod:@"+Redstone (Extended 2:00) / +Glowstone (Tier II)"]];
    [arr addObject:[self makeBrew:@"Potion of Strength" ing:@"Blaze Powder" base:@"Awkward Potion" eff:@"+130% Melee Damage" mod:@"+Redstone (8:00) / +Glowstone (Tier II +260%)"]];
    [arr addObject:[self makeBrew:@"Potion of Swiftness" ing:@"Sugar" base:@"Awkward Potion" eff:@"+20% Speed & FOV" mod:@"+Redstone (8:00) / +Glowstone (Tier II +40%)"]];
    [arr addObject:[self makeBrew:@"Potion of Fire Resistance" ing:@"Magma Cream" base:@"Awkward Potion" eff:@"Immune to Fire & Lava damage (3:00)" mod:@"+Redstone (Extended 8:00)"]];
    [arr addObject:[self makeBrew:@"Potion of Night Vision" ing:@"Golden Carrot" base:@"Awkward Potion" eff:@"Full brightness in darkness & underwater (3:00)" mod:@"+Redstone (Extended 8:00)"]];
    [arr addObject:[self makeBrew:@"Potion of Invisibility" ing:@"Fermented Spider Eye" base:@"Potion of Night Vision" eff:@"Makes player invisible to mobs (3:00)" mod:@"+Redstone (Extended 8:00)"]];
    [arr addObject:[self makeBrew:@"Potion of Poison" ing:@"Spider Eye" base:@"Awkward Potion" eff:@"Depletes health down to 1 HP" mod:@"+Redstone (2:00) / +Glowstone (Tier II)"]];
    [arr addObject:[self makeBrew:@"Potion of Weakness" ing:@"Fermented Spider Eye" base:@"Water Bottle" eff:@"-0.5 Melee damage. Cures Zombie Villagers with Golden Apple" mod:@"+Redstone (4:00)"]];
    [arr addObject:[self makeBrew:@"Potion of Slowness" ing:@"Fermented Spider Eye" base:@"Potion of Swiftness / Fire Res." eff:@"-15% Movement speed" mod:@"+Redstone (Extended 4:00)"]];
    [arr addObject:[self makeBrew:@"Potion of Harming" ing:@"Fermented Spider Eye" base:@"Potion of Healing / Poison" eff:@"Instant 6 (Tier I) / 12 (Tier II) Damage" mod:@"+Glowstone (Tier II)"]];
    self.brewing = arr;
}

- (NSArray *)filterRecipesWithQuery:(NSString *)query {
    if (query.length == 0) return self.recipes;
    NSPredicate *pred = [NSPredicate predicateWithFormat:@"name CONTAINS[cd] %@ OR category CONTAINS[cd] %@ OR ingredientsSummary CONTAINS[cd] %@", query, query, query];
    return [self.recipes filteredArrayUsingPredicate:pred];
}

- (NSArray *)filterMobsWithQuery:(NSString *)query {
    if (query.length == 0) return self.mobs;
    NSPredicate *pred = [NSPredicate predicateWithFormat:@"name CONTAINS[cd] %@ OR type CONTAINS[cd] %@ OR drops CONTAINS[cd] %@ OR behavior CONTAINS[cd] %@", query, query, query, query];
    return [self.mobs filteredArrayUsingPredicate:pred];
}

- (NSArray *)filterBlocksWithQuery:(NSString *)query {
    if (query.length == 0) return self.blocks;
    NSPredicate *pred = [NSPredicate predicateWithFormat:@"name CONTAINS[cd] %@ OR category CONTAINS[cd] %@ OR tool CONTAINS[cd] %@ OR notes CONTAINS[cd] %@", query, query, query, query];
    return [self.blocks filteredArrayUsingPredicate:pred];
}

@end
