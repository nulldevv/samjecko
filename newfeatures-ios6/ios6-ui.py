import sys
from pathlib import Path
from vncdotool import api

secret = Path.home() / ".config/ios6agent/vnc-pass"

if not secret.exists():
    sys.exit("VNC password not configured")

if len(sys.argv) < 2:
    sys.exit("Usage: ios6-ui.py capture FILE | tap X Y | swipe X1 Y1 X2 Y2 | power | home")

password = secret.read_text()
command = sys.argv[1]

# Use direct connection to device VNC port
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

    elif command == "power":
        client.mousePress(2)
        print("Power button pressed")

    elif command == "home":
        client.mousePress(3)
        print("Home button pressed")

    else:
        sys.exit("Invalid command or arguments")