# Chai

**Freestanding, zero-libc, dual-architecture Python 3 runtime** built purely on the [Sapphire](../sapphire) toolchain (**Hydro** + contract-proven portable **Sapphire** assembly).

Chai synthesizes the strongest architectural choices from [Espresso](../espresso) (ECMAScript) and [Kahlua](../kahlua) (Lua 5.5), tailored specifically for Python 3 semantics and performance:

- **Zero-global, OS-agnostic embedding (`chai/lib.asm`)** — 0 bytes emitted on import (`region rodata` + `region text`), embedder-owned `VmState`, zero libc, zero OS syscalls in core, strict-W^X freestanding `EXE1` compatible.
- **8-byte NaN-boxed `Val`** — dual-qNaN canonicalized IEEE-754 `float` (`copysign` safe, anti-tag-forgery), 48-bit inline signed `int` (`i48`, seamless promotion to arbitrary-precision `PyBigInt`), inline `None`/`bool`/`NotImplemented`/`Ellipsis`, and 48-bit guarded GC pointers.
- **32-bit fixed-width Register VM** — `iABC` / `iABx` / `iAsBx` / `isJ` ISA with `OP_EXT` widening, immutable `PyCodeImm` / mutable `PyCode` split (shareable read-only `CBC1` bytecode), zero-cost exception tables, and indexed cell/freevar closures.
- **Python-native data structures** — PEP 393 compact strings with per-VM seeded SipHash-1-3, PEP 412 compact insertion-ordered `dict`, Python `2^61 - 1` unified numeric hashing, and (planned in M2) per-type `ShapeTable` inline slots + 4-way `AttrIC` PIC.
- **Growable segmented allocator & stop-the-world tri-color mark-sweep GC** — O(1) bitmask small bins (`<= 256B`) + bump-pointer tail cursor, explicit shadow root stack, off-heap gray stack, and deterministic `with` / PEP 442 `__del__` support.
- **Tasteful Dual-Arch W^X JIT (M4)** — AArch64 + x86-64 Tier-1 Register Method JIT on a bounded LRU W^X slab (`std/os/vm.asm`), inline `i48` + `f64` math, counted `range` GPR loop pinning, OSR, and exception-aware deopt.

## Build & Verify

```bash
# Recompile src/*.hydro -> chai/*.asm
make hydro

# Static multi-ABI Sapphire contract proofs (x86-64 & AArch64 across Linux/macOS/Windows)
make check

# Build native + cross-arch standalone CLIs
make cli

# Run native core tests, differential CPython conformance tests (aapcs64 + qemu-x86_64), and EXE1 smoke build
make test exe
```

## CLI Usage

```bash
./build/chai_a64 -c "print(sum(range(101)))"
./build/chai_a64 script.py
./build/chai_a64 --disasm -c "def f(x): return x + 1"
./build/chai_a64 --fuel 1000000 -c "while True: pass"
```

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the full design, tradeoffs, invariants, and milestone roadmap.
