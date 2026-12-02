from vncdotool import api
import time

password = "CONFIGURE_LOCALLY"

with api.connect("device.example.invalid::5900", password=password, timeout=15) as client:
    print("Connected - toggling Test module in Settings")
    
    # Go to home screen page 1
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
    
    # Scroll to find our tweak entry (around 5-6 scrolls down)
    for i in range(6):
        client.mouseMove(150, 600)
        client.mouseDown(1)
        client.mouseDrag(150, 200, step=10)
        client.mouseUp(1)
        time.sleep(0.8)
    
    time.sleep(1)
    
    # Tap where our tweak entry should be to open PreferenceBundle
    # Try a few positions in the left sidebar lower area
    tap_positions = [(150, 450), (150, 500), (150, 550), (200, 500)]
    for j, (x, y) in enumerate(tap_positions):
        print(f"Tapping ({x}, {y}) to open PreferenceBundle")
        client.mouseMove(x, y)
        client.mousePress(1)
        time.sleep(2)
        client.captureScreen(f"/path/to/newfeatures-ios6/prefbundle_open_{j}.png")
        
        # If PreferenceBundle opened, we should see module toggles on the right side
        # Try to tap the Test module toggle (right side of screen)
        # On iPad Settings, right pane is roughly x=400-900
        print("Looking for Test module toggle on right side...")
        toggle_positions = [(600, 300), (600, 350), (600, 400), (700, 300), (700, 350), (700, 400)]
        for k, (tx, ty) in enumerate(toggle_positions):
            client.mouseMove(tx, ty)
            client.mousePress(1)
            time.sleep(0.5)
        
        # Go back
        client.mouseMove(150, 150)
        client.mousePress(1)
        time.sleep(1)
    
    print("Toggle test complete")