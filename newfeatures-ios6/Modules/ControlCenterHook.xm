#import <UIKit/UIKit.h>
#import <substrate.h>
#import "ModuleManager.h"

// Hook to handle swipe up gesture from bottom edge
%hook UIWindow

- (void)sendEvent:(UIEvent *)event {
    %orig(event);
    
    // Check for swipe up from bottom edge
    NSSet *touches = [event allTouches];
    if (touches && [touches count] == 1) {
        UITouch *touch = [touches anyObject];
        CGPoint location = [touch locationInView:self];
        CGPoint prevLocation = [touch previousLocationInView:self];
        
        // Detect swipe up from bottom 30 points
        if (touch.phase == UITouchPhaseMoved && prevLocation.y > self.bounds.size.height - 30 && location.y < prevLocation.y - 20) {
            // Swipe up detected - show Control Center
            ModuleManager *manager = [ModuleManager sharedInstance];
            id ccModule = [manager moduleForIdentifier:@"controlcenter"];
            if (ccModule && [ccModule isEnabled]) {
                // Trigger show via notification to avoid hook recursion
                [[NSNotificationCenter defaultCenter] postNotificationName:@"IOS6ModernFeaturesShowControlCenter" object:nil];
            }
        }
    }
}

%end