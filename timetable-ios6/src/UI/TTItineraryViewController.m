#import "TTItineraryViewController.h"
#import "TTTripViewController.h"
#import "TTRowCell.h"
#import "TTIcons.h"
#import "TNCommon.h"

typedef NS_ENUM(NSInteger, TTItineraryRowType) {
    TTItineraryRowTypeRide,
    TTItineraryRowTypeWalk,
    TTItineraryRowTypeWait
};

@interface TTItineraryRow : NSObject
@property (nonatomic, assign) TTItineraryRowType type;
@property (nonatomic, strong) TTLeg *leg;
@property (nonatomic, copy) NSString *waitStation;
@property (nonatomic, assign) NSInteger waitMinutes;
@end

@implementation TTItineraryRow
@end

@interface TTItineraryViewController ()
@property (nonatomic, strong) TTItinerary *itinerary;
@property (nonatomic, copy) NSArray *rows;
@end

@implementation TTItineraryViewController

+ (UIImage *)walkIcon
{
    static UIImage *cached = nil;
    if (cached) return cached;
    CGSize size = CGSizeMake(24, 24);
    UIGraphicsBeginImageContextWithOptions(size, NO, [UIScreen mainScreen].scale);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    UIColor *color = [UIColor colorWithRed:0.40 green:0.45 blue:0.52 alpha:1.0];
    [color setFill];
    [color setStroke];
    CGContextSetLineWidth(ctx, 1.8);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextSetLineJoin(ctx, kCGLineJoinRound);

    // Head
    CGContextFillEllipseInRect(ctx, CGRectMake(9.5, 2.0, 5.0, 5.0));

    // Torso
    CGContextMoveToPoint(ctx, 12, 7.5);
    CGContextAddLineToPoint(ctx, 11, 13.5);
    CGContextStrokePath(ctx);

    // Arms
    CGContextMoveToPoint(ctx, 7.5, 11.5);
    CGContextAddLineToPoint(ctx, 12, 9.0);
    CGContextAddLineToPoint(ctx, 16.5, 11.0);
    CGContextStrokePath(ctx);

    // Left leg
    CGContextMoveToPoint(ctx, 11, 13.5);
    CGContextAddLineToPoint(ctx, 8.5, 17.5);
    CGContextAddLineToPoint(ctx, 7.0, 21.5);
    CGContextStrokePath(ctx);

    // Right leg
    CGContextMoveToPoint(ctx, 11, 13.5);
    CGContextAddLineToPoint(ctx, 14.0, 17.0);
    CGContextAddLineToPoint(ctx, 16.5, 21.5);
    CGContextStrokePath(ctx);

    cached = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return cached;
}

- (instancetype)initWithItinerary:(TTItinerary *)itinerary
{
    self = [super initWithStyle:UITableViewStylePlain];
    if (self) {
        self.itinerary = itinerary;
        self.title = [NSString stringWithFormat:@"%@ → %@", TTTimeString(itinerary.start, itinerary.tz), TTTimeString(itinerary.end, itinerary.tz)];
        [self buildRows];
    }
    return self;
}

- (void)buildRows
{
    NSMutableArray *rows = [NSMutableArray array];
    NSArray *legs = self.itinerary.legs;
    NSInteger legCount = legs.count;

    for (NSInteger i = 0; i < legCount; i++) {
        TTLeg *leg = legs[i];
        TTLeg *nextLeg = (i + 1 < legCount) ? legs[i + 1] : nil;

        if ([leg isWalk]) {
            TTItineraryRow *row = [[TTItineraryRow alloc] init];
            row.type = TTItineraryRowTypeWalk;
            row.leg = leg;
            [rows addObject:row];

            // If there's a next leg and it's a transit ride, check for wait at the boarding stop
            if (nextLeg && ![nextLeg isWalk]) {
                NSTimeInterval waitSec = [nextLeg.start timeIntervalSinceDate:leg.end];
                NSInteger waitMin = (NSInteger)(waitSec / 60.0 + 0.5);
                if (waitMin >= 2) {
                    TTItineraryRow *waitRow = [[TTItineraryRow alloc] init];
                    waitRow.type = TTItineraryRowTypeWait;
                    waitRow.waitStation = nextLeg.fromName ?: leg.toName;
                    waitRow.waitMinutes = waitMin;
                    [rows addObject:waitRow];
                } else if (waitMin < 0) {
                    TTItineraryRow *waitRow = [[TTItineraryRow alloc] init];
                    waitRow.type = TTItineraryRowTypeWait;
                    waitRow.waitStation = nextLeg.fromName ?: leg.toName;
                    waitRow.waitMinutes = waitMin;
                    [rows addObject:waitRow];
                }
            }
        } else {
            // Transit ride
            TTItineraryRow *row = [[TTItineraryRow alloc] init];
            row.type = TTItineraryRowTypeRide;
            row.leg = leg;
            [rows addObject:row];

            // If next leg is ALSO a transit ride (direct transfer without walking), calculate wait
            if (nextLeg && ![nextLeg isWalk]) {
                NSTimeInterval waitSec = [nextLeg.start timeIntervalSinceDate:leg.end];
                NSInteger waitMin = (NSInteger)(waitSec / 60.0 + 0.5);
                if (waitMin >= 1) {
                    TTItineraryRow *waitRow = [[TTItineraryRow alloc] init];
                    waitRow.type = TTItineraryRowTypeWait;
                    waitRow.waitStation = leg.toName ?: nextLeg.fromName;
                    waitRow.waitMinutes = waitMin;
                    [rows addObject:waitRow];
                } else if (waitMin < 0) {
                    TTItineraryRow *waitRow = [[TTItineraryRow alloc] init];
                    waitRow.type = TTItineraryRowTypeWait;
                    waitRow.waitStation = leg.toName ?: nextLeg.fromName;
                    waitRow.waitMinutes = waitMin;
                    [rows addObject:waitRow];
                }
            }
        }
    }
    self.rows = rows;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.tableView.rowHeight = TTRowHeight;
    UILabel *footer = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, self.tableView.bounds.size.width, 50)];
    footer.text = [NSString stringWithFormat:@"%@ · %@", TTDayString(self.itinerary.start, self.itinerary.tz), TTDurationString(self.itinerary.duration)];
    footer.textAlignment = UITextAlignmentCenter;
    footer.textColor = [UIColor grayColor];
    footer.backgroundColor = [UIColor clearColor];
    footer.font = [UIFont systemFontOfSize:13];
    footer.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.tableView.tableFooterView = footer;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return self.rows.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (indexPath.row >= (NSInteger)self.rows.count) return TTRowHeight;
    TTItineraryRow *row = self.rows[indexPath.row];
    if (row.type == TTItineraryRowTypeWait) return 32.0;
    if (row.type == TTItineraryRowTypeWalk) return 46.0;
    return TTRowHeight;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    TTItineraryRow *rowItem = self.rows[indexPath.row];

    if (rowItem.type == TTItineraryRowTypeWait) {
        static NSString *waitId = @"waitCell";
        UITableViewCell *tcell = [tableView dequeueReusableCellWithIdentifier:waitId];
        if (!tcell) {
            tcell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:waitId];
            tcell.backgroundColor = [UIColor colorWithRed:0.94 green:0.95 blue:0.97 alpha:1];
            tcell.textLabel.font = [UIFont boldSystemFontOfSize:12];
            tcell.detailTextLabel.font = [UIFont systemFontOfSize:12];
            tcell.selectionStyle = UITableViewCellSelectionStyleNone;
        }

        NSInteger waitMin = rowItem.waitMinutes;
        NSString *station = rowItem.waitStation ?: @"";

        if (waitMin < 0) {
            tcell.imageView.image = [TTIcons warningIcon];
            tcell.textLabel.text = station.length ? [NSString stringWithFormat:L(@"Transfer at %@"), station] : L(@"Transfer");
            tcell.textLabel.textColor = [UIColor redColor];
            tcell.detailTextLabel.text = L(@"Connection missed!");
            tcell.detailTextLabel.textColor = [UIColor redColor];
        } else if (waitMin < 3) {
            tcell.imageView.image = [TTIcons warningIcon];
            tcell.textLabel.text = station.length ? [NSString stringWithFormat:L(@"Transfer at %@"), station] : L(@"Transfer");
            tcell.textLabel.textColor = [UIColor colorWithRed:0.85 green:0.20 blue:0.10 alpha:1];
            tcell.detailTextLabel.text = [NSString stringWithFormat:L(@"Short transfer: %ld min"), (long)waitMin];
            tcell.detailTextLabel.textColor = [UIColor colorWithRed:0.85 green:0.20 blue:0.10 alpha:1];
        } else {
            tcell.imageView.image = nil;
            tcell.textLabel.text = station.length ? [NSString stringWithFormat:L(@"Transfer at %@"), station] : L(@"Transfer");
            tcell.textLabel.textColor = [UIColor colorWithRed:0.25 green:0.35 blue:0.45 alpha:1];
            tcell.detailTextLabel.text = [NSString stringWithFormat:L(@"%ld min transfer"), (long)waitMin];
            tcell.detailTextLabel.textColor = [UIColor colorWithRed:0.4 green:0.45 blue:0.5 alpha:1];
        }
        return tcell;
    }

    if (rowItem.type == TTItineraryRowTypeWalk) {
        static NSString *walkId = @"walkCell";
        UITableViewCell *wcell = [tableView dequeueReusableCellWithIdentifier:walkId];
        if (!wcell) {
            wcell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:walkId];
            wcell.backgroundColor = [UIColor colorWithRed:0.98 green:0.98 blue:0.99 alpha:1];
            wcell.textLabel.font = [UIFont boldSystemFontOfSize:14];
            wcell.textLabel.textColor = [UIColor colorWithRed:0.20 green:0.25 blue:0.30 alpha:1];
            wcell.detailTextLabel.font = [UIFont systemFontOfSize:12];
            wcell.detailTextLabel.textColor = [UIColor grayColor];
            wcell.selectionStyle = UITableViewCellSelectionStyleNone;
            wcell.imageView.image = [TTItineraryViewController walkIcon];
        }

        TTLeg *leg = rowItem.leg;
        NSString *dest = leg.toName;
        if (!dest.length || [dest isEqualToString:@"END"] || [dest isEqualToString:@"START"] || [dest localizedCaseInsensitiveCompare:@"Cíl"] == NSOrderedSame || [dest localizedCaseInsensitiveCompare:@"Cil"] == NSOrderedSame) {
            wcell.textLabel.text = L(@"Walk to destination");
        } else {
            wcell.textLabel.text = [NSString stringWithFormat:L(@"Walk to %@"), dest];
        }
        NSMutableArray *parts = [NSMutableArray array];
        [parts addObject:TTDurationString(leg.duration)];
        if (leg.distance > 0) [parts addObject:TTDistanceString(leg.distance)];
        [parts addObject:[NSString stringWithFormat:@"%@ → %@", TTTimeString(leg.start, leg.tz), TTTimeString(leg.end, leg.tz)]];
        wcell.detailTextLabel.text = [parts componentsJoinedByString:@" · "];
        return wcell;
    }

    static NSString *identifier = @"leg";
    TTRowCell *cell = (TTRowCell *)[tableView dequeueReusableCellWithIdentifier:identifier];
    if (!cell) cell = [[TTRowCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];

    TTLeg *leg = rowItem.leg;

    [cell setBadge:leg.route ?: TTModeName(leg.mode) color:leg.color textColor:leg.textColor];
    NSString *from = leg.fromName;
    if (leg.fromTrack.length) from = [NSString stringWithFormat:@"%@ (%@)", from, [NSString stringWithFormat:L(@"platform %@"), leg.fromTrack]];
    cell.primaryLabel.text = from;
    NSMutableArray *parts = [NSMutableArray array];
    [parts addObject:[NSString stringWithFormat:@"→ %@ %@", leg.toName, TTTimeString(leg.end, leg.tz)]];
    if (leg.headsign.length) [parts addObject:leg.headsign];
    if (leg.stops > 0) [parts addObject:[NSString stringWithFormat:L(@"%ld stops"), (long)leg.stops]];
    cell.secondaryLabel.text = [parts componentsJoinedByString:@" · "];
    UIColor *color = nil;
    NSString *status = TTDelayText([leg delayMinutes], leg.cancelled, leg.realTime, &color);
    [cell setTime:TTTimeString(leg.start, leg.tz) struck:leg.cancelled status:status statusColor:color];

    cell.accessoryType = (leg.tripId.length || leg.intermediateStopCalls.count) ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
    cell.selectionStyle = (leg.tripId.length || leg.intermediateStopCalls.count) ? UITableViewCellSelectionStyleBlue : UITableViewCellSelectionStyleNone;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.row >= (NSInteger)self.rows.count) return;

    TTItineraryRow *rowItem = self.rows[indexPath.row];
    if (rowItem.type != TTItineraryRowTypeRide) return;

    TTLeg *leg = rowItem.leg;
    if (leg.intermediateStopCalls.count || leg.tripId.length) {
        TTTripViewController *vc = [[TTTripViewController alloc] initWithLeg:leg];
        [self.navigationController pushViewController:vc animated:YES];
    }
}

@end
