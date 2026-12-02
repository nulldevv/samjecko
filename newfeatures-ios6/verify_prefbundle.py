from vncdotool import api
import time

password = "CONFIGURE_LOCALLY"

with api.connect("device.example.invalid::5900", password=password, timeout=15) as client:
    print("Connected - trying to open PreferenceBundle")
    
    # Ensure we're on home screen page 1
    for _ in range(3):
        client.mouseMove(200, 384)
        client.mouseDown(1)
        client.mouseDrag(800, 384, step=20)
        client.mouseUp(1)
        time.sleep(0.5)
    time.sleep(1)
    
    # Tap Settings icon
    client.mouseMove(100, 150)
    client.mousePress(1)
    time.sleep(3)
    
    # Scroll down to find our tweak (around 5th-6th scroll)
    for i in range(6):
        client.mouseMove(150, 600)
        client.mouseDown(1)
        client.mouseDrag(150, 200, step=10)
        client.mouseUp(1)
        time.sleep(0.8)
    
    time.sleep(1)
    client.captureScreen("/path/to/newfeatures-ios6/settings_before_tap.png")
    
    # Tap where our tweak entry should be (left sidebar, lower area)
    # Try a few positions
    tap_positions = [(150, 400), (150, 450), (150, 500), (150, 550), (200, 450), (200, 500)]
    for j, (x, y) in enumerate(tap_positions):
        print(f"Tapping ({x}, {y}) - attempt {j+1}")
        client.mouseMove(x, y)
        client.mousePress(1)
        time.sleep(2)
        client.captureScreen(f"/path/to/newfeatures-ios6/settings_tap_{j}_{x}_{y}.png")
        
        # Go back to sidebar
        client.mouseMove(150, 150)
        client.mousePress(1)
        time.sleep(0.5)
    
    print("PreferenceBundle exploration complete")