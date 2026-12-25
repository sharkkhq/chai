"""Run with build.ps1 -Test on Windows."""
import os
import socket
import subprocess
import sys

assert sys.argv[1:] == ['two words']
assert sys.platform == 'win32' and os.name == 'nt'
assert os.getpid() > 0 and os.getenv('OS') == 'Windows_NT'
assert 'windows_cli.py' in os.listdir('tests')
assert socket.gethostbyname('localhost') == '127.0.0.1'

folder = 'build/chai-' + str(os.getpid()) + '-' + chr(0x8336)
os.mkdir(folder)
script = folder + '/test script.py'
try:
    with open(script, 'w') as f:
        f.write('import sys\nprint(len(sys.stdin.read()))\nprint(repr(sys.argv[1:]))\n')
    args = ['', 'a b', 'a"b', 'last\\', 'x' * 1200]
    p = subprocess.run([sys.executable, script] + args, input=b'x' * 100000,
                       capture_output=True, timeout=10)
    assert p.returncode == 0 and p.stderr == b''
    assert p.stdout.decode().splitlines() == ['100000', repr(args)]
finally:
    if os.path.exists(script):
        os.remove(script)
    os.rmdir(folder)

r, w = os.pipe()
os.close(w)
assert os.read(r, 1) == b''
os.close(r)
print('Windows CLI OK')
