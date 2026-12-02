import subprocess
import sys

# Test with very short timeout
cmd = [
    "ssh",
    "-o", "HostKeyAlgorithms=+ssh-rsa",
    "-o", "PubkeyAcceptedAlgorithms=+ssh-rsa",
    "-o", "ConnectTimeout=3",
    "-o", "ConnectionAttempts=1",
    "-o", "PreferredAuthentications=password",
    "-o", "PubkeyAuthentication=no",
    "-o", "NumberOfPasswordPrompts=1",
    "root@device.example.invalid",
    "echo TEST"
]

try:
    proc = subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    stdout, stderr = proc.communicate(input=b"CONFIGURE_LOCALLY\n", timeout=10)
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