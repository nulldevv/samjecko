import subprocess

cmd = """
gdb -batch -ex "set architecture arm" -ex "set arm fallback-mode thumb" -ex "set arm force-mode thumb" -ex "target binary /tmp/imp1.bin" -ex "x/30i 0"
"""
res = subprocess.run(cmd, shell=True, capture_output=True, text=True)
print("=== dictationIsEnabled (0x2498) ===")
print(res.stdout)

cmd2 = """
gdb -batch -ex "set architecture arm" -ex "set arm fallback-mode thumb" -ex "set arm force-mode thumb" -ex "target binary /tmp/imp2.bin" -ex "x/40i 0"
"""
res2 = subprocess.run(cmd2, shell=True, capture_output=True, text=True)
print("=== setDictationIsEnabled: (0x25b4) ===")
print(res2.stdout)
