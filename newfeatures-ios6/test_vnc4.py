from vncdotool.client import VNCDoToolClient
import sys

try:
    client = VNCDoToolClient("device.example.invalid", 5900)
    client.connect()
    print("VNC connected")
    client.captureScreen("/path/to/newfeatures-ios6/test_vnc.png")
    print("Screenshot saved")
    client.disconnect()
except Exception as e:
    print(f"Error: {e}")
    sys.exit(1)