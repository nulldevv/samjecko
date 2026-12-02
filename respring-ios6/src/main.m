#import <UIKit/UIKit.h>
#import "RSAppDelegate.h"
#import "RSHelper.h"
#import <unistd.h>
#import <stdio.h>
#import <string.h>

int main(int argc, char *argv[])
{
    // Detect if run from command line (SSH, terminal, or /usr/bin/respring symlink)
    BOOL isCLI = NO;
    if (argv[0] && strstr(argv[0], "Respring.app") == NULL) {
        isCLI = YES;
    } else if (isatty(STDIN_FILENO) || isatty(STDOUT_FILENO) || isatty(STDERR_FILENO)) {
        isCLI = YES;
    } else if (getenv("SSH_CONNECTION") != NULL || getenv("SSH_CLIENT") != NULL || getenv("SSH_TTY") != NULL) {
        isCLI = YES;
    } else if (argc > 1 && strcmp(argv[1], "--cli") == 0) {
        isCLI = YES;
    }

    if (isCLI) {
        if (argc > 1 && (strcmp(argv[1], "-h") == 0 || strcmp(argv[1], "--help") == 0)) {
            printf("Respring for iOS\n");
            printf("Usage: respring\n");
            printf("Restarts SpringBoard immediately.\n");
            return 0;
        }
        printf("[Respring] Restarting SpringBoard...\n");
        RSReloadSpringBoard();
        return 0;
    }

    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([RSAppDelegate class]));
    }
}
