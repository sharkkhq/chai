# Chai

**Freestanding, zero-libc, dual-architecture Python 3.12 runtime** with a **W^X Tier-1.5 Method + OSR JIT**, **58+ native & frozen standard library modules**, **`ctypes` FFI**, and **CPython 3.12 Stable ABI (`abi3`) `.so` C-extension support**, built purely on the [Sapphire](../sapphire) toolchain (**Hydro** + contract-proven portable **Sapphire** assembly, zero C compiler, zero linker).

Chai synthesizes the strongest architectural ideas from [Espresso](../espresso) and [Kahlua](../kahlua), engineered specifically for Python 3.12 semantics:

- **Zero-libc, zero-OS, zero-global core (`chai/lib.asm`)** — 0 bytes emitted on import (`region rodata` + `region text`), caller-owned 768-byte `VmState`, strict-W^X freestanding `EXE1` compatible, **736 KiB** standalone static single-binary CLI (`build/chai_a64`, `build/chai_x64`).
- **Zero-linker Dynamic CLI (`build/chai_dyn_a64`, `build/chai_dyn_x64`)** — built with Sapphire's `std/elf64_dyn.asm` + 6-ABI `std/ffi.asm`, supporting `ctypes` (calling `libm.so.6`, `libz.so.1`, `libsqlite3.so.0`, etc.) and exporting CPython 3.12 Stable ABI (`abi3`) symbols in `.dynsym`/`.hash` (`src/cpyapi.hydro`) so unmodified `.abi3.so` C-extensions load directly via `import`.
- **8-byte NaN-boxed `Val`** — dual-qNaN canonicalized IEEE-754 `float` (`copysign` safe, anti-tag-forgery), signed 48-bit inline integers (`i48`) seamlessly promoting/demoting with arbitrary-precision base-$2^{32}$ `PyBigInt` (Knuth Algorithm D divmod, exact `M_61 = 2^61 - 1` unified numeric hash), `complex`, `memoryview`, inline `None`/`bool`/`NotImplemented`/`Ellipsis`, and 48-bit VA-guarded GC pointers.
- **32-bit Register VM & Verified `CBC1` Bytecode** — fixed-width `iABC`/`iABx`/`iAsBx`/`isJ` ISA, immutable `PyCodeImm` / mutable `PyCode` split, zero-cost exception tables, strict `src/cbc.hydro` bytecode verifier, PEP 709 inlined comprehensions, zero-alloc `OP_CALL_KW`, and indexed `PyCell` closures.
- **Full Python 3.12 Object Model & Language** — real `PyType` singletons for all builtins (`type(1) is int`, `bool` subclasses `int`), builtin subclassing (`PyInstance.base_val`), custom metaclasses (`type.__new__`, `object.__new__`, `__prepare__`), PEP 487 `__init_subclass__` & `__set_name__`, `__class_getitem__`, C3 MRO, per-type `ShapeTable` inline slots (`INLINE_SLOTS = 8`) with lazy `__dict__` spill, descriptors (`@property`, `@classmethod`, `@staticmethod`), `super()`, PEP 570 positional-only `/`, starred literal & target unpacking (`[1, *xs]`, `{**d1, **d2}`, `a, *mid, b = seq`), `@`/`@=` matmul, `complex`, `async for`/`async with`, `except*`, PEP 695 `type Alias = ...`, `exec`/`eval`/`compile`/`globals`/`locals`, PEP 634 `match`/`case`, PEP 572 walrus `:=`, PEP 526 annotations, detachable generators (`yield`, `yield from`, `.send()`/`.throw()`/`.close()`, PEP 479), and `async def`/`await`.
- **Growable Segmented Allocator & Tri-Color GC** — O(1) bitmask small bins (`<= 256B`) + bump tail cursor, shadow root stack, off-heap gray stack, PEP 442 safepoint-drained `__del__` finalizers, `weak_list` weak references, and `EMFILE` retry-after-GC in host file I/O.
- **Dual-Arch W^X Tier-1.5 Method + OSR JIT (`src/jit_a64.hydro` + `src/jit_x64.hydro` + `chai/jit_rt.asm`)** — AArch64 & x86-64 (SysV/Darwin/Win64) native machine code on a bounded 2 MiB W^X slab (`std/os/vm.asm`), OSR at loop backedges, inline `i48`/`f64` math & comparisons, inline `range`/`list` iteration, validated global slot caching, **inline `AttrIC` shape-guarded attribute loads & stores**, direct native self-recursion with logical depth tracking, and O(N log N) bottom-up stable merge sort.
- **58+ Native & Frozen Standard Library Modules + PEP 405 `venv`** — native Sapphire zero-libc `zlib`/`gzip`/`bz2`/`zipfile` (`std/compress/`), `hashlib` (SHA-256/384/512 + BLAKE2b), `unicodedata` (Unicode 16.0.0 via `std/unicode.asm`), `math` (`std/math/float64.asm`), `json`, `struct`, `random`, `time`, `gc`, `weakref`, `_chai_cbc`, cross-OS `os`/`os.path`/`pathlib`/`shutil`/`tempfile`/`secrets`/`subprocess`/`socket`/`http.client`/`urllib.request`/`threading`/`ctypes`, plus `venv` (`chai -m venv <dir>`), `site` (`.pth`), `importlib.metadata`, `builtins`, `types`, `inspect`, `traceback`, `posixpath`, `warnings`, `binascii`, `stat`, `itertools`, `functools`, `collections`, `heapq`, `bisect`, `operator`, `base64`, `copy`, `string`, `io`, `contextlib`, `asyncio`, `statistics`, `fractions`, `re`, `dataclasses`, `enum`, `abc`, `typing`, `csv`, `textwrap`, `fnmatch`, `pprint`, `argparse`, `datetime`, `unittest`. Runs unmodified upstream CPython 3.12 stdlib `.py` modules (`colorsys`, `bisect`, `heapq`, `fnmatch`, `textwrap`, `difflib`, `shlex`, `quopri`, `keyword`, `operator`, `stat`, `genericpath`).

- **Real-World Python Ecosystem Compatibility** — executes unmodified upstream PyPI packages directly (`jinja2`, `markupsafe`, `PyYAML`, `packaging`, `jsonpointer`, `jsonpatch`, `iniparse`, `configobj`, `distro`, `ninja_syntax`, `idna`), 47+ unmodified upstream CPython 3.12 stdlib `.py` modules, `ctypes` against system shared libraries (`libm.so.6`, `libz.so.1`, `libsqlite3.so.0`), and unmodified CPython 3.12 Stable ABI (`.abi3.so`) C-extensions.

---

## Benchmarks vs CPython 3.12

Measured on Linux AArch64 (`./build/chai_a64`, **828 KiB** standalone zero-libc binary) against host `/usr/bin/python3` (Python 3.12.16) using our freestanding `bench/measure.asm` wrapper for true kernel peak RSS (`wait4` `ru_maxrss`) and `CLOCK_MONOTONIC` timing (9-run median). Every workload is verified byte-for-byte against CPython stdout.

| Workload | Chai (ms) | CPython 3.12 (ms) | Speed Ratio | Chai RSS (KiB) | CPython RSS (KiB) | RSS Ratio |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `01_startup` | **0.94** | 8.64 | **0.11× (9.2× faster)** | **896** | 7,952 | **0.11× (8.9× less)** |
| `02_int_loop` | **5.39** | 51.36 | **0.10× (9.5× faster)** | **896** | 7,952 | **0.11× (8.9× less)** |
| `03_fib28` | **10.11** | 36.56 | **0.28× (3.6× faster)** | **896** | 7,952 | **0.11× (8.9× less)** |
| `04_list_dict` | **7.66** | 13.08 | **0.59× (1.7× faster)** | **1,792** | 8,464 | **0.21× (4.7× less)** |
| `05_strings_comp` | **12.63** | 12.13 | **1.04× (parity)** | **2,816** | 8,208 | **0.34× (2.9× less)** |
| `06_closures` | **7.11** | 14.84 | **0.48× (2.1× faster)** | **1,792** | 8,080 | **0.22× (4.5× less)** |
| `07_bigint_crypto` | **16.45** | 18.17 | **0.91× (1.1× faster)** | **2,816** | 8,208 | **0.34× (2.9× less)** |
| `08_sets_fstrings` | **15.42** | 16.96 | **0.91× (1.1× faster)** | **2,816** | 8,336 | **0.34× (3.0× less)** |
| `09_oop_shapes` | **14.96** | 14.96 | **1.00× (parity)** | **2,560** | 8,336 | **0.31× (3.3× less)** |
| `10_generators_json_hash` | **6.27** | 18.89 | **0.33× (3.0× faster)** | **1,792** | 13,244 | **0.14× (7.4× less)** |

---

## Build & Verification

```bash
make hydro      # Recompile src/*.hydro -> chai/*.asm
make check      # Static Sapphire contract proofs across 6 ABIs (917/917 proven, 0 findings)
make windows    # Cross-build build/chai_a64.exe and build/chai_x64.exe
make cli        # Build static (chai_a64, chai_x64) + dynamic ctypes/abi3 (chai_dyn_a64, chai_dyn_x64)
make test       # Native core tests + 55 differential CPython tests (aapcs64 + qemu-x86_64) + ctypes/abi3 .so test
make exe        # Build dual-arch freestanding strict-W^X EXE1 smoke binaries
make bench      # Run benchmark suite vs host CPython 3 with freestanding RSS measurement
make all        # Run hydro + check + cli + test + exe
```

On Windows 10 (1903+) or Windows 11, use `./build.ps1 -Test` in PowerShell with a sibling Sapphire checkout, or pass `-Sapphire C:\path\to\sapphire.exe`. This builds both static CLIs from the checked-in assembly and runs the compatible binaries. The x64 PE host embeds a position-independent SysV core so the VM, JIT and codecs keep their six-register convention; only host calls cross to Win64. ARM64 uses Win64 throughout. Both builds support `ctypes.CDLL` for Windows DLLs and anonymous or file-backed `mmap` with explicit lengths. The FFI supports up to six GP and four floating-point arguments on ARM64, or six positional arguments on x64. CPython `.pyd` extensions and POSIX-only operations are not supported.

## CLI Usage

```bash
./build/chai_a64 -c "import math, zlib, hashlib; print(math.gcd(48, 18), len(zlib.compress(b'chai'*50)), hashlib.blake2b(b'chai').hexdigest()[:16])"
./build/chai_a64 script.py arg1 arg2
./build/chai_a64 -m venv .venv
./build/chai_a64 --disasm -c "def f(x): return x + 1"
./build/chai_a64 --fuel 1000000 -c "while True: pass"
./build/chai_a64 --max-memory 4194304 script.py
./build/chai_dyn_a64 -c "import ctypes; m = ctypes.CDLL('libm.so.6'); m.cos.argtypes=[ctypes.c_double]; m.cos.restype=ctypes.c_double; print(m.cos(0.0))"
```

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the full architecture, invariants, and milestone design.
