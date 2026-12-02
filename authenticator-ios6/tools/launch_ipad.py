import subprocess

cy = """
[[objc_getClass("SBAwayController") sharedAwayController] unlockWithSound:0];
var app = [[SBApplicationController sharedInstance] applicationWithDisplayIdentifier:@"com.ios6.authenticator"];
[[SBUIController sharedInstance] activateApplicationAnimated:app];
"""
f = open("/tmp/l.cy", "w")
f.write(cy)
f.close()

subprocess.call(["cycript", "-p", "SpringBoard", "/tmp/l.cy"])
