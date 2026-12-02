#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <sys/stat.h>
#import <fcntl.h>
#import <unistd.h>
#import <pthread.h>

static int pipe_fd = -1;
static pthread_t pipe_thread;
static BOOL thread_running = NO;

@interface UITouch (Private)
- (id)initWithLocation:(CGPoint)location;
@end

@interface UIEvent (Private)
- (id)initWithTouches:(NSSet *)touches;
@end

void process_command(NSString *cmd) {
    NSData *data = [cmd dataUsingEncoding:NSUTF8StringEncoding];
    NSError *error = nil;
    NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:data options:0 error:&error];
    if (error || !dict) {
        NSLog(@"iostouchtest: Invalid JSON: %@", error);
        return;
    }

    NSString *action = dict[@"action"];
    if (!action) return;

    UIApplication *app = [UIApplication sharedApplication];
    
    if ([action isEqualToString:@"tap"]) {
        double x = [dict[@"x"] doubleValue];
        double y = [dict[@"y"] doubleValue];
        
        CGPoint point = CGPointMake(x, y);
        UITouch *touch = [[UITouch alloc] initWithLocation:point];
        UIEvent *event = [[UIEvent alloc] initWithTouches:[NSSet setWithObject:touch]];
        
        [app sendEvent:event];
        [touch release];
        [event release];
        NSLog(@"iostouchtest: Tap at (%.0f, %.0f)", x, y);
    }
    else if ([action isEqualToString:@"swipe"]) {
        double x1 = [dict[@"x1"] doubleValue];
        double y1 = [dict[@"y1"] doubleValue];
        double x2 = [dict[@"x2"] doubleValue];
        double y2 = [dict[@"y2"] doubleValue];
        
        // Simple swipe: begin at x1,y1, move to x2,y2, end
        int steps = 10;
        for (int i = 0; i <= steps; i++) {
            double t = (double)i / steps;
            double x = x1 + (x2 - x1) * t;
            double y = y1 + (y2 - y1) * t;
            
            CGPoint point = CGPointMake(x, y);
            UITouch *touch = [[UITouch alloc] initWithLocation:point];
            UIEvent *event = [[UIEvent alloc] initWithTouches:[NSSet setWithObject:touch]];
            
            [app sendEvent:event];
            [touch release];
            [event release];
            usleep(10000);
        }
        NSLog(@"iostouchtest: Swipe from (%.0f,%.0f) to (%.0f,%.0f)", x1, y1, x2, y2);
    }
    else if ([action isEqualToString:@"home"]) {
        NSLog(@"iostouchtest: Home button not implemented via sendEvent");
    }
}

void* pipe_reader(void* arg) {
    char buffer[4096];
    while (thread_running) {
        ssize_t n = read(pipe_fd, buffer, sizeof(buffer) - 1);
        if (n > 0) {
            buffer[n] = '\0';
            // Process each line as a separate command
            NSString *str = [NSString stringWithUTF8String:buffer];
            NSArray *lines = [str componentsSeparatedByString:@"\n"];
            for (NSString *line in lines) {
                line = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                if ([line length] > 0) {
                    // Call on main thread using CFRunLoop
                    CFRunLoopPerformBlock(CFRunLoopGetMain(), kCFRunLoopCommonModes, ^{
                        process_command(line);
                    });
                    CFRunLoopWakeUp(CFRunLoopGetMain());
                }
            }
        } else if (n == 0) {
            // EOF - pipe closed, reopen
            usleep(100000);
        } else {
            if (errno != EAGAIN && errno != EWOULDBLOCK) {
                usleep(100000);
            }
        }
    }
    return NULL;
}

%ctor {
    NSLog(@"iostouchtest: Loading...");
    
    // Create named pipe
    const char *pipe_path = "/tmp/iostouch_pipe";
    unlink(pipe_path);
    if (mkfifo(pipe_path, 0666) != 0) {
        NSLog(@"iostouchtest: Failed to create pipe: %s", strerror(errno));
        return;
    }
    
    // Open in non-blocking mode
    pipe_fd = open(pipe_path, O_RDONLY | O_NONBLOCK);
    if (pipe_fd < 0) {
        NSLog(@"iostouchtest: Failed to open pipe: %s", strerror(errno));
        return;
    }
    
    thread_running = YES;
    pthread_create(&pipe_thread, NULL, pipe_reader, NULL);
    NSLog(@"iostouchtest: Ready, listening on %s", pipe_path);
}

%dtor {
    thread_running = NO;
    if (pipe_fd >= 0) {
        close(pipe_fd);
        pipe_fd = -1;
    }
    unlink("/tmp/iostouch_pipe");
    pthread_join(pipe_thread, NULL);
    NSLog(@"iostouchtest: Unloaded");
}