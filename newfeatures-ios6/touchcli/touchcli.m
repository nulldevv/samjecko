#import <Foundation/Foundation.h>
#import <sys/stat.h>
#import <fcntl.h>
#import <unistd.h>

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 2) {
            fprintf(stderr, "Usage: %s tap X Y | swipe X1 Y1 X2 Y2 | home\n", argv[0]);
            return 1;
        }

        const char *pipe_path = "/tmp/iostouch_pipe";
        
        // Check if pipe exists
        struct stat st;
        if (stat(pipe_path, &st) != 0) {
            fprintf(stderr, "Error: Pipe not found at %s. Is the iostouchtest tweak installed and running?\n", pipe_path);
            return 1;
        }

        // Open pipe for writing
        int fd = open(pipe_path, O_WRONLY | O_NONBLOCK);
        if (fd < 0) {
            fprintf(stderr, "Error: Failed to open pipe: %s\n", strerror(errno));
            return 1;
        }

        NSDictionary *cmd = nil;
        
        if (strcmp(argv[1], "tap") == 0 && argc == 4) {
            int x = atoi(argv[2]);
            int y = atoi(argv[3]);
            cmd = @{@"action": @"tap", @"x": @(x), @"y": @(y)};
            printf("Sending tap at (%d, %d)...\n", x, y);
        } 
        else if (strcmp(argv[1], "swipe") == 0 && argc == 6) {
            int x1 = atoi(argv[2]);
            int y1 = atoi(argv[3]);
            int x2 = atoi(argv[4]);
            int y2 = atoi(argv[5]);
            cmd = @{@"action": @"swipe", @"x1": @(x1), @"y1": @(y1), @"x2": @(x2), @"y2": @(y2)};
            printf("Sending swipe from (%d,%d) to (%d,%d)...\n", x1, y1, x2, y2);
        }
        else if (strcmp(argv[1], "home") == 0) {
            cmd = @{@"action": @"home"};
            printf("Sending home button...\n");
        }
        else {
            fprintf(stderr, "Unknown command or invalid arguments\n");
            close(fd);
            return 1;
        }

        NSError *error = nil;
        NSData *data = [NSJSONSerialization dataWithJSONObject:cmd options:0 error:&error];
        if (error) {
            fprintf(stderr, "JSON error: %s\n", [[error localizedDescription] UTF8String]);
            close(fd);
            return 1;
        }

        NSString *json = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
        json = [json stringByAppendingString:@"\n"];
        
        const char *bytes = [json UTF8String];
        ssize_t written = write(fd, bytes, strlen(bytes));
        close(fd);

        if (written > 0) {
            printf("Command sent successfully\n");
            return 0;
        } else {
            fprintf(stderr, "Failed to write to pipe: %s\n", strerror(errno));
            return 1;
        }
    }
}