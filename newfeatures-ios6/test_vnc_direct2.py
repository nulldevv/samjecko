from vncdotool import api
with api.connect("device.example.invalid::5900", password="CONFIGURE_LOCALLY", timeout=10) as client:
    print("VNC direct connected")
    client.captureScreen("/path/to/newfeatures-ios6/test_vnc_direct.png")
    print("Screenshot saved")