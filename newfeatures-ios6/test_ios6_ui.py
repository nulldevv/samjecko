import sys
from pathlib import Path
from vncdotool import api

password = "CONFIGURE_LOCALLY"

if len(sys.argv) < 2:
    sys.exit("Usage: test_ios6_ui.py capture FILE | tap X Y | swipe X1 Y1 X2 Y2")

command = sys.argv[1]

with api.connect("device.example.invalid::5900", password=password, timeout=15) as client:
    if command == "capture" and len(sys.argv) == 3:
        output = Path(sys.argv[2])
        output.parent.mkdir(parents=True, exist_ok=True)
        client.captureScreen(str(output))
        print(f"Screenshot saved: {output}")

    elif command == "tap" and len(sys.argv) == 4:
        client.mouseMove(int(sys.argv[2]), int(sys.argv[3]))
        client.mousePress(1)
        print("Tap completed")

    elif command == "swipe" and len(sys.argv) == 6:
        x1, y1, x2, y2 = map(int, sys.argv[2:6])
        client.mouseMove(x1, y1)
        client.mouseDown(1)
        try:
            client.mouseDrag(x2, y2, step=12)
        finally:
            client.mouseUp(1)
        print("Swipe completed")

    else:
        sys.exit("Invalid command or arguments")