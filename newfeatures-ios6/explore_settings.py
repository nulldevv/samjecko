from vncdotool import api
import time

password = "CONFIGURE_LOCALLY"

with api.connect("device.example.invalid::5900", password=password, timeout=15) as client:
    print("Connected - trying Settings")
    
    # Go to page 1
    for _ in range(3):
        client.mouseMove(200, 384)
        client.mouseDown(1)
        client.mouseDrag(800, 384, step=20)
        client.mouseUp(1)
        time.sleep(0.5)
    time.sleep(1)
    
    # Tap Settings icon (typically top-left, first icon)
    print("Tapping Settings icon at (100, 150)")
    client.mouseMove(100, 150)
    client.mousePress(1)
    time.sleep(3)
    
    client.captureScreen("/path/to/newfeatures-ios6/settings_01_opened.png")
    print("Captured Settings")
    
    # Scroll down left sidebar to find our tweak
    # Left sidebar area: x=50-300, y=150-650
    # Drag from bottom to top to scroll down
    for i in range(5):
        print(f"Scroll {i+1}")
        client.mouseMove(150, 600)
        client.mouseDown(1)
        client.mouseDrag(150, 200, step=10)
        client.mouseUp(1)
        time.sleep(1)
        client.captureScreen(f"/path/to/newfeatures-ios6/settings_02_scroll_{i}.png")
    
    # Now scroll back up
    for i in range(3):
        print(f"Scroll up {i+1}")
        client.mouseMove(150, 200)
        client.mouseDown(1)
        client.mouseDrag(150, 500, step=10)
        client.mouseUp(1)
        time.sleep(1)
        client.captureScreen(f"/path/to/newfeatures-ios6/settings_03_scrollup_{i}.png")
    
    # Tap around where our tweak might be (lower third of sidebar)
    test_taps = [
        (150, 400), (150, 450), (150, 500), (150, 550), (150, 600),
        (200, 400), (200, 450), (200, 500), (200, 550), (200, 600),
    ]
    
    for j, (x, y) in enumerate(test_taps):
        print(f"Tapping ({x}, {y})")
        client.mouseMove(x, y)
        client.mousePress(1)
        time.sleep(2)
        client.captureScreen(f"/path/to/newfeatures-ios6/settings_04_tap_{j}_{x}_{y}.png")
        
        # Go back to sidebar
        client.mouseMove(150, 150)
        client.mousePress(1)
        time.sleep(0.5)
    
    print("Settings exploration complete")