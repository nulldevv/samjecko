from vncdotool import api
import time

password = "CONFIGURE_LOCALLY"

with api.connect("device.example.invalid::5900", password=password, timeout=15) as client:
    print("Connected")
    
    # Wake up
    client.mouseMove(512, 384)
    client.mousePress(1)
    time.sleep(0.5)
    
    # Capture initial state
    client.captureScreen("/path/to/newfeatures-ios6/explore_01_home.png")
    print("Captured home screen")
    time.sleep(1)
    
    # Swipe right to left (next page)
    client.mouseMove(800, 384)
    client.mouseDown(1)
    client.mouseDrag(200, 384, step=20)
    client.mouseUp(1)
    time.sleep(1)
    client.captureScreen("/path/to/newfeatures-ios6/explore_02_page2.png")
    print("Captured page 2")
    
    # Swipe left to right (back to page 1)
    client.mouseMove(200, 384)
    client.mouseDown(1)
    client.mouseDrag(800, 384, step=20)
    client.mouseUp(1)
    time.sleep(1)
    
    # Try tapping Settings area (top left area, first icon row)
    # iOS 6 iPad home screen: 1024x768, icons roughly at:
    # Row 1: y~150, Row 2: y~300, Row 3: y~450, Row 4: y~600
    # Col 1: x~150, Col 2: x~300, Col 3: x~450, Col 4: x~600
    # Settings is often at (150, 150) or similar
    
    test_coords = [
        (150, 150),  # Top left icon
        (300, 150),  # Top second icon
        (450, 150),  # Top third icon
        (150, 300),  # Second row first
        (300, 300),  # Second row second
    ]
    
    for i, (x, y) in enumerate(test_coords):
        client.mouseMove(x, y)
        client.mousePress(1)
        time.sleep(2)
        client.captureScreen(f"/path/to/newfeatures-ios6/explore_03_tap_{i}_{x}_{y}.png")
        print(f"Tapped ({x}, {y}), captured")
        
        # Try to go back home (home button - but we can't simulate hardware button via VNC)
        # Try tapping top-left status bar area to potentially dismiss
        client.mouseMove(50, 20)
        client.mousePress(1)
        time.sleep(1)
    
    print("Exploration complete")