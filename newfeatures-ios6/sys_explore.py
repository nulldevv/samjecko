from vncdotool import api
import time

password = "CONFIGURE_LOCALLY"

with api.connect("device.example.invalid::5900", password=password, timeout=15) as client:
    print("Connected - systematic exploration")
    
    # Ensure we're on home screen page 1
    for _ in range(3):
        client.mouseMove(200, 384)
        client.mouseDown(1)
        client.mouseDrag(800, 384, step=20)
        client.mouseUp(1)
        time.sleep(0.5)
    
    time.sleep(1)
    client.captureScreen("/path/to/newfeatures-ios6/sys_01_page1.png")
    
    # Grid search for Settings/Cydia - tap each icon position
    # iOS 6 iPad icon grid: 4x5 or 5x4, starting around (100, 150) with ~150px spacing
    rows = 5
    cols = 4
    start_x, start_y = 100, 150
    spacing_x, spacing_y = 170, 150
    
    for row in range(rows):
        for col in range(cols):
            x = start_x + col * spacing_x
            y = start_y + row * spacing_y
            if x > 900 or y > 700:
                continue
            
            print(f"Tapping grid ({row},{col}) at ({x},{y})")
            client.mouseMove(x, y)
            client.mousePress(1)
            time.sleep(2)
            
            client.captureScreen(f"/path/to/newfeatures-ios6/sys_grid_{row}_{col}_{x}_{y}.png")
            
            # Try to go back - tap top-left status bar
            client.mouseMove(50, 20)
            client.mousePress(1)
            time.sleep(0.5)
            
            # Also try home gesture - swipe up from bottom (but no home button simulation)
    
    print("Grid exploration complete")