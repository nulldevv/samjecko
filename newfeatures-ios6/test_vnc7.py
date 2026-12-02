from vncdotool.client import VNCDoToolClient
import sys

client = VNCDoToolClient()
try:
    client.makeConnection("device.example.invalid", 5900)
    print("VNC connected")
    client.captureScreen("/path/to/newfeatures-ios6/test_vnc.png")
    print("Screenshot saved")
    client.transport.loseConnection()
except Exception as e:
    print(f"Error: {e}")
    import traceback
    traceback.print_exc()
    sys.exit(1)