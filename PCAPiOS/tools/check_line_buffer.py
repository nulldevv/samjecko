from pathlib import Path
import os, subprocess, tempfile

source = Path(__file__).with_suffix('.c')
with tempfile.TemporaryDirectory() as temporary:
    executable = Path(temporary)/'line-buffer-tests'
    # Host compiler/assembler, independent of any Theos environment.
    environment = dict(os.environ, PATH=os.defpath)
    subprocess.run(['cc', '-std=c99', '-D_POSIX_C_SOURCE=200809L', '-Wall', '-Wextra',
                    '-Werror', '-pthread', '-fsanitize=address,undefined', '-fno-omit-frame-pointer',
                    str(source), '-o', str(executable)], check=True, env=environment)
    subprocess.run([str(executable)], check=True, env=environment)
