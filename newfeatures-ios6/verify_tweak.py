from vncdotool import api
import time

password = "CONFIGURE_LOCALLY"

with api.connect("device.example.invalid::5900", password=password, timeout=15) as client:
    print("Connected - verifying tweak in Settings")
    
    # Ensure we're on home screen page 1 (swipe right to left 3 times)
    for _ in range(3):
        client.mouseMove(200, 384)
        client.mouseDown(1)
        client.mouseDrag(800, 384, step=20)
        client.mouseUp(1)
        time.sleep(0.5)
    time.sleep(1)
    
    # Tap Settings icon (typically top-left, first icon at ~100,150)
    print("Tapping Settings icon at (100, 150)")
    client.mouseMove(100, 150)
    client.mousePress(1)
    time.sleep(3)
    
    client.captureScreen("/path/to/newfeatures-ios6/settings_01_opened.png")
    print("Captured Settings main view")
    
    # Scroll down left sidebar to find our tweak
    # Left sidebar area: x=50-300, y=150-650
    # Drag from bottom to top to scroll down
    for i in range(8):
        print(f"Scroll {i+1}")
        client.mouseMove(150, 600)
        client.mouseDown(1)
        client.mouseDrag(150, 200, step=10)
        client.mouseUp(1)
        time.sleep(1)
        client.captureScreen(f"/path/to/newfeatures-ios6/settings_scroll_{i}.png")
    
    # Also scroll back up a bit
    for i in range(3):
        print(f"Scroll up {i+1}")
        client.mouseMove(150, 200)
        client.mouseDown(1)
        client.mouseDrag(150, 500, step=10)
        client.mouseUp(1)
        time.sleep(1)
        client.captureScreen(f"/path/to/newfeatures-ios6/settings_scrollup_{i}.png")
    
    print("Settings exploration complete")