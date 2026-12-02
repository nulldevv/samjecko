import subprocess

cy = 'throw [UIApp.keyWindow recursiveDescription];\n'
f = open("/tmp/dump.cy", "w")
f.write(cy)
f.close()

subprocess.call(["cycript", "-p", "Authenticator", "/tmp/dump.cy"])
