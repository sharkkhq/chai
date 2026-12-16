# Chai

**Freestanding, zero-libc, dual-architecture Python 3.12 runtime** with a **W^X Tier-1 Method + OSR JIT** and **36 freestanding standard library modules**, built purely on the [Sapphire](../sapphire) toolchain (**Hydro** + contract-proven portable **Sapphire** assembly).

Chai synthesizes the strongest architectural ideas from [Espresso](../espresso) and [Kahlua](../kahlua), engineered specifically for Python 3 semantics:

- **Zero-libc, zero-OS, zero-global core (`chai/lib.asm`)** — 0 bytes emitted on import (`region rodata` + `region text`), caller-owned 768-byte `VmState`, strict-W^X freestanding `EXE1` compatible, **568 KiB** standalone single-binary CLI.
- **8-byte NaN-boxed `Val`** — dual-qNaN canonicalized IEEE-754 `float` (`copysign` safe, anti-tag-forgery), signed 48-bit inline integers (`i48`) seamlessly promoting/demoting with arbitrary-precision base-$2^{32}$ `PyBigInt` (Knuth Algorithm D divmod, exact `M_61 = 2^61 - 1` unified numeric hash), inline `None`/`bool`/`NotImplemented`/`Ellipsis`, and 48-bit VA-guarded GC pointers.
- **32-bit Register VM & Verified `CBC1` Bytecode** — fixed-width `iABC`/`iABx`/`iAsBx`/`isJ` ISA, immutable `PyCodeImm` / mutable `PyCode` split, zero-cost exception tables, strict `src/cbc.hydro` bytecode verifier, PEP 709 inlined comprehensions, zero-alloc `OP_CALL_KW`, and indexed `PyCell` closures.
- **Full Python 3 Object Model & Language** — `PyType`, C3 MRO, per-type `ShapeTable` inline slots (`INLINE_SLOTS = 8`) with lazy `__dict__` spill, descriptors (`@property`, `@classmethod`, `@staticmethod`, custom data/non-data), 0-arg & 2-arg `super()`, full dunder protocols, decorators, `with` context managers, custom exceptions + `raise E from C`, PEP 634 `match`/`case`, PEP 572 walrus `:=`, PEP 526 annotations (`__annotations__`), detachable generators (`yield`, `yield from`, `.send()`/`.throw()`/`.close()`, PEP 479, generator expressions), and `async def`/`await`.
- **Growable Segmented Allocator & Tri-Color GC** — O(1) bitmask small bins (`<= 256B`) + bump tail cursor, shadow root stack, off-heap gray stack, PEP 442 safepoint-drained `__del__` finalizers, `weak_list` weak references, and `EMFILE` retry-after-GC in host file I/O.
- **Dual-Arch W^X Tier-1 Method + OSR JIT (`src/jit_a64.hydro` + `src/jit_x64.hydro` + `chai/jit_rt.asm`)** — AArch64 & x86-64 (SysV/Darwin/Win64) native machine code on a bounded 2 MiB W^X slab (`std/os/vm.asm`), OSR at loop backedges, inline `i48`/`f64` math & comparisons, inline `range`/`list` iteration, validated global slot caching, direct native self-recursion with logical depth tracking, and active-frame-safe slab management.
- **36 Freestanding Standard Library Modules & `venv` Ergonomics** — native `sys`, `math` (`std/math_f64.asm`), `json`, `hashlib` (FIPS 180-4 SHA-256/384/512 via `std/crypto/sha256.asm` & `sha512.asm`), `struct`, `random`, `time`, `gc`, `weakref`, `_chai_cbc`, plus lazily loaded `itertools`, `functools`, `collections`, `heapq`, `bisect`, `operator`, `base64`, `copy`, `string`, `io` (`open()`, `StringIO`, `BytesIO`), `contextlib`, `asyncio`, `statistics`, `fractions`, `re`, `os`, `os.path`, `dataclasses`, `enum`, `abc`, `typing`, `pathlib`, `csv`, `textwrap`, `fnmatch`, `pprint`, `argparse`, `datetime`, `unittest`. Automatically honors `VIRTUAL_ENV` and `PYTHONPATH` in `sys.path`.

---

## Benchmarks vs CPython 3.12

Measured on Linux AArch64 (`./build/chai_a64`, **568 KiB** standalone binary) against host `/usr/bin/python3` (Python 3.12.16) using our freestanding `bench/measure.asm` wrapper for true kernel peak RSS (`wait4` `ru_maxrss`) and `CLOCK_MONOTONIC` timing. Every workload is verified byte-for-byte against CPython stdout.

| Workload | Chai (ms) | CPython 3.12 (ms) | Speed Ratio | Chai RSS (KiB) | CPython RSS (KiB) | RSS Ratio |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `01_startup` | **0.67** | 8.89 | **0.08× (13× faster)** | **512** | 7,948 | **0.06× (15× less)** |
| `02_int_loop` | **12.73** | 55.03 | **0.23× (4.3× faster)** | **640** | 7,948 | **0.08× (12× less)** |
| `03_fib28` | **10.15** | 38.61 | **0.26× (3.8× faster)** | **640** | 7,948 | **0.08× (12× less)** |
| `04_list_dict` | 80.49 | 15.52 | 5.19× | **1,536** | 8,464 | **0.18× (5.5× less)** |
| `05_strings_comp` | 30.79 | 12.44 | 2.47× | **1,536** | 8,208 | **0.19× (5.3× less)** |
| `06_closures` | 18.99 | 15.67 | 1.21× | **1,536** | 8,080 | **0.19× (5.3× less)** |
| `07_bigint_crypto` | 43.26 | 16.80 | 2.57× | **1,536** | 8,208 | **0.19× (5.3× less)** |
| `08_sets_fstrings` | 54.47 | 17.43 | 3.12× | **1,536** | 8,336 | **0.18× (5.4× less)** |
| `09_oop_shapes` | 41.30 | 15.93 | 2.59× | **1,536** | 8,336 | **0.18× (5.4× less)** |
| `10_generators_json_hash` | **5.03** | 20.11 | **0.25× (4.0× faster)** | **1,408** | 13,240 | **0.11× (9.4× less)** |

---

## Build & Verification

```bash
make hydro      # Recompile src/*.hydro -> chai/*.asm
make check      # Static Sapphire contract proofs across 6 ABIs (764/764 proven, 0 findings)
make cli        # Build standalone build/chai_a64 and build/chai_x64
make test       # Native core tests + 50 differential CPython tests (aapcs64 + qemu-x86_64)
make exe        # Build dual-arch freestanding strict-W^X EXE1 smoke binaries
make bench      # Run benchmark suite vs host CPython 3 with freestanding RSS measurement
make all        # Run hydro + check + cli + test + exe
```

## CLI Usage

```bash
./build/chai_a64 -c "import math, hashlib; print(math.gcd(48, 18), hashlib.sha256(b'chai').hexdigest()[:16])"
./build/chai_a64 script.py arg1 arg2
./build/chai_a64 -m mymodule
./build/chai_a64 --disasm -c "def f(x): return x + 1"
./build/chai_a64 --fuel 1000000 -c "while True: pass"
./build/chai_a64 --max-memory 4194304 script.py
VIRTUAL_ENV=.venv ./build/chai_a64 script.py
```

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the full architecture, invariants, and milestone design.
