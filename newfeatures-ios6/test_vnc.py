import vncdotool
client = vncdotool.api.connect("device.example.invalid:5900")
print("VNC connected")
client.captureScreen("test_vnc.png")
print("Screenshot saved")
client.disconnect()