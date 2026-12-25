"""Run with build.ps1 -Test on Windows."""
import ctypes
import mmap
import os
import select
import socket
import subprocess
import sys
import tempfile

assert sys.argv[1:] == ['two words']
assert sys.platform == 'win32' and os.name == 'nt'
assert os.getpid() > 0 and os.getenv('OS') == 'Windows_NT'
for name in (None, sys.executable):
    module = ctypes.CDLL(name)
    ctypes._dlclose(module._handle)
kernel = ctypes.CDLL('kernel32.dll')
assert kernel.GetCurrentProcessId() == os.getpid()
assert kernel.lstrlenA(b'Windows') == 7
crt = ctypes.CDLL('ucrtbase.dll')
assert ctypes.sizeof(ctypes.c_long) == ctypes.sizeof(ctypes.c_ulong) == 4
assert ctypes.c_long(0xffffffff).value == -1
crt.sqrtf.restype = ctypes.c_float
assert crt.sqrtf(ctypes.c_float(6.25)) == 2.5
crt.ldexp.restype = ctypes.c_double
assert crt.ldexp(ctypes.c_double(1.25), 3) == 10.0
try:
    kernel.ChaiMissingSymbol
except AttributeError:
    pass
else:
    raise AssertionError('missing symbol resolved')
assert 'windows_cli.py' in os.listdir('tests')
assert os.path.basename(sys.executable).endswith('.exe')
assert os.path.normpath('C:/a/../b') == 'C:' + os.sep + 'b'
assert socket.gethostbyname('localhost') == '127.0.0.1'
listener = socket.socket()
listener.bind(('127.0.0.1', 0))
listener.listen(1)
assert not select.select([listener], [], [], 0)[0]
client = socket.create_connection(listener.getsockname())
assert select.select([listener], [], [], 2)[0]
peer, address = listener.accept()
client.sendall(b'hello')
assert peer.recv(5) == b'hello'
peer.close()
client.close()
listener.close()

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

with mmap.mmap(-1, 8192) as pages:
    pages.seek(4094)
    assert pages.write(b'pages') == 5
    pages.flush()
    pages.seek(4094)
    assert pages.read(5) == b'pages'
assert pages.closed
with mmap.mmap(-1, 32, access=mmap.ACCESS_READ) as pages:
    assert pages.read(4) == bytes(4)

fd, path = tempfile.mkstemp(dir='build')
try:
    assert os.write(fd, b'abcdef') == 6
    with mmap.mmap(fd, 6) as pages:
        assert pages.write(b'Hello!') == 6
        pages.flush()
        try:
            pages.flush(4, 3)
        except ValueError:
            pass
        else:
            raise AssertionError('out-of-range flush accepted')
    with mmap.mmap(fd, 6, access=mmap.ACCESS_COPY) as pages:
        pages.write(b'local')
    with mmap.mmap(fd, 6, access=mmap.ACCESS_READ) as pages:
        assert pages.read(6) == b'Hello!'
finally:
    os.close(fd)
    os.remove(path)

r, w = os.pipe()
os.close(w)
assert os.read(r, 1) == b''
os.close(r)
print('Windows CLI OK')
