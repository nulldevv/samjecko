#import "RSHelper.h"
#import <notify.h>
#import <signal.h>
#import <unistd.h>
#import <stdlib.h>
#import <string.h>
#import <sys/sysctl.h>
#import <sys/types.h>
#import <spawn.h>

static void SpawnKillall(const char *proc)
{
    pid_t pid = 0;
    char *const argv[] = { (char *)"killall", (char *)"-9", (char *)proc, NULL };
    posix_spawnp(&pid, "killall", NULL, NULL, argv, NULL);
}

void RSReloadSpringBoard(void)
{
    // 1. Notify tweaks to flush state / settings
    notify_post("com.saurik.Cydia.Respring");
    notify_post("com.apple.language.changed");

    // 2. Terminate SpringBoard cleanly via process table
    int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0 };
    size_t size = 0;
    if (sysctl(mib, 4, NULL, &size, NULL, 0) == 0 && size > 0) {
        struct kinfo_proc *procs = (struct kinfo_proc *)malloc(size);
        if (procs && sysctl(mib, 4, procs, &size, NULL, 0) == 0) {
            size_t count = size / sizeof(struct kinfo_proc);
            for (size_t i = 0; i < count; i++) {
                const char *name = procs[i].kp_proc.p_comm;
                if (name && (strcmp(name, "SpringBoard") == 0)) {
                    pid_t pid = procs[i].kp_proc.p_pid;
                    kill(pid, SIGTERM);
                    kill(pid, SIGKILL);
                }
            }
        }
        if (procs) free(procs);
    }

    // 3. System killall fallback via posix_spawnp
    SpawnKillall("SpringBoard");

    // 4. Terminate our own process so we don't linger
    exit(0);
}
