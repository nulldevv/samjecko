#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <mach/mach.h>

// GraphicsServices function pointers
typedef void* (*GSCopyPurpleSystemEventPort_t)(void);
typedef mach_port_t (*GSGetPurpleSystemEventPort_t)(void);
typedef void* (*GSEventCreateTouchEvent_t)(mach_port_t, int, int, int, int, int, int, int, int);
typedef int (*GSEventSend_t)(void*, mach_port_t);

static GSEventCreateTouchEvent_t GSEventCreateTouchEvent = NULL;
static GSEventSend_t GSEventSend = NULL;
static GSGetPurpleSystemEventPort_t GSGetPurpleSystemEventPort = NULL;
static void* gs_handle = NULL;

bool load_graphics_services() {
    gs_handle = dlopen("/tmp/GraphicsServices", RTLD_LAZY);
    if (!gs_handle) {
        fprintf(stderr, "dlopen failed: %s\n", dlerror());
        return false;
    }

    GSEventCreateTouchEvent = (GSEventCreateTouchEvent_t)dlsym(gs_handle, "GSEventCreateTouchEvent");
    GSEventSend = (GSEventSend_t)dlsym(gs_handle, "GSEventSend");
    GSGetPurpleSystemEventPort = (GSGetPurpleSystemEventPort_t)dlsym(gs_handle, "GSGetPurpleSystemEventPort");

    // Also try alternative symbol names
    if (!GSEventCreateTouchEvent) {
        GSEventCreateTouchEvent = (GSEventCreateTouchEvent_t)dlsym(gs_handle, "_GSCreateSyntheticTouchEvent");
    }
    if (!GSEventSend) {
        GSEventSend = (GSEventSend_t)dlsym(gs_handle, "GSEventSend");
    }

    fprintf(stderr, "GSEventCreateTouchEvent: %p\n", GSEventCreateTouchEvent);
    fprintf(stderr, "GSEventSend: %p\n", GSEventSend);
    fprintf(stderr, "GSGetPurpleSystemEventPort: %p\n", GSGetPurpleSystemEventPort);

    return GSEventCreateTouchEvent && GSEventSend;
}

void unload_graphics_services() {
    if (gs_handle) {
        dlclose(gs_handle);
        gs_handle = NULL;
    }
}

bool inject_touch(int x, int y, bool down) {
    if (!GSEventCreateTouchEvent || !GSEventSend) return false;

    mach_port_t port = GSGetPurpleSystemEventPort ? GSGetPurpleSystemEventPort() : 0;
    if (!port) {
        fprintf(stderr, "Failed to get purple system event port\n");
        return false;
    }

    // Phase: 0 = began, 1 = moved, 2 = ended, 3 = cancelled
    int phase = down ? 0 : 2;

    void* event = GSEventCreateTouchEvent(port, 1, x, y, phase, 0, 0, 1, 0);
    if (!event) {
        fprintf(stderr, "GSEventCreateTouchEvent returned NULL\n");
        return false;
    }

    int result = GSEventSend(event, port);
    if (result != 0) {
        fprintf(stderr, "GSEventSend failed: %d\n", result);
        return false;
    }

    return true;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 2) {
            fprintf(stderr, "Usage: %s tap X Y | swipe X1 Y1 X2 Y2\n", argv[0]);
            return 1;
        }

        if (!load_graphics_services()) {
            fprintf(stderr, "Failed to load GraphicsServices functions\n");
            return 1;
        }

        bool success = false;

        if (strcmp(argv[1], "tap") == 0 && argc == 4) {
            int x = atoi(argv[2]);
            int y = atoi(argv[3]);
            inject_touch(x, y, true);
            usleep(50000);
            inject_touch(x, y, false);
            success = true;
            printf("Tap at (%d, %d) injected via GraphicsServices\n", x, y);
        } else if (strcmp(argv[1], "swipe") == 0 && argc == 6) {
            int x1 = atoi(argv[2]);
            int y1 = atoi(argv[3]);
            int x2 = atoi(argv[4]);
            int y2 = atoi(argv[5]);

            inject_touch(x1, y1, true);
            usleep(50000);

            int steps = 10;
            for (int i = 1; i <= steps; i++) {
                int x = x1 + (x2 - x1) * i / steps;
                int y = y1 + (y2 - y1) * i / steps;
                // For swipe, we need "moved" phase (1)
                // But GSEventCreateTouchEvent might not support it directly
                // We'll just re-call with began/ended for each point
                inject_touch(x, y, true);
                usleep(10000);
            }

            inject_touch(x2, y2, false);
            success = true;
            printf("Swipe from (%d,%d) to (%d,%d) injected\n", x1, y1, x2, y2);
        } else {
            fprintf(stderr, "Unknown command or invalid arguments\n");
        }

        unload_graphics_services();
        return success ? 0 : 1;
    }
}