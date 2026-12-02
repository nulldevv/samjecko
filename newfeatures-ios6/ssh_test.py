import subprocess
import sys

cmd = [
    "ssh",
    "-o", "HostKeyAlgorithms=+ssh-rsa",
    "-o", "PubkeyAcceptedAlgorithms=+ssh-rsa",
    "-o", "ConnectTimeout=10",
    "-o", "PreferredAuthentications=password",
    "-o", "PubkeyAuthentication=no",
    "root@device.example.invalid",
    "echo SSH_WORKS"
]

try:
    proc = subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    stdout, stderr = proc.communicate(input=b"CONFIGURE_LOCALLY\n", timeout=15)
    print(f"Exit code: {proc.returncode}")
    print(f"stdout: {stdout.decode()}")
    print(f"stderr: {stderr.decode()}")
except subprocess.TimeoutExpired:
    proc.kill()
    print("TIMEOUT")
except Exception as e:
    print(f"Error: {e}")