import subprocess
import sys

cmd = [
    "scp",
    "-O",
    "-o", "HostKeyAlgorithms=+ssh-rsa",
    "-o", "PubkeyAcceptedAlgorithms=+ssh-rsa",
    "-o", "ConnectTimeout=10",
    "-o", "PreferredAuthentications=password",
    "-o", "PubkeyAuthentication=no",
    "-o", "NumberOfPasswordPrompts=1",
    "/path/to/newfeatures-ios6/packages/com.local.ios6modernfeatures_0.1.0_iphoneos-arm.deb",
    "root@device.example.invalid:/var/root/"
]

try:
    proc = subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    stdout, stderr = proc.communicate(input=b"CONFIGURE_LOCALLY\n", timeout=30)
    print(f"Exit code: {proc.returncode}")
    print(f"stdout: {stdout.decode()}")
    print(f"stderr: {stderr.decode()}")
except subprocess.TimeoutExpired:
    proc.kill()
    stdout, stderr = proc.communicate()
    print(f"TIMEOUT - Exit code: {proc.returncode}")
    print(f"stdout: {stdout.decode() if stdout else ''}")
    print(f"stderr: {stderr.decode() if stderr else ''}")
except Exception as e:
    print(f"Error: {e}")
    import traceback
    traceback.print_exc()