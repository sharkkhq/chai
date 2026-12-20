# Chai — Agent & Developer Guide

Freestanding, zero-libc **Python 3** runtime written in **Hydro** (`src/*.hydro`) and contract-proven portable **Sapphire** assembly (`chai/*.asm`, `cli/chai.asm`).

## Layout & Source of Truth
- **`chai/lib.asm`**: Zero-byte-on-import public API (`region rodata` + `region text`, `alias` exports, `// hydro:` FFI headers). Pass `--prune` to dead-strip unused regions in freestanding `EXE1` targets.
- **Hydro sources (`src/*.hydro` -> `chai/*.asm`)**:
  - `src/core.hydro`: 8-byte NaN-boxed `Val`, growable segmented allocator, stop-the-world tri-color GC, SipHash-1-3, unified `M_61` numeric hash, PEP 393 `PyStr`, PEP 412 `PyDict`, `PyList`, `PyTuple`, `PyRange`, `PyCodeImm`/`PyCode`, `PyFunc`, `CallFrame`, `VmState`.
  - `src/lexer.hydro`: Indentation-aware Python 3 lexer (`INDENT`/`DEDENT`/`NEWLINE`, implicit line joining, string/numeric literals).
  - `src/parser.hydro`: Recursive-descent + Pratt parser allocating into a flat growable `AstArena`.
  - `src/comp.hydro`: Scope analyzer (`LOCAL`/`CELL`/`FREE`/`GLOBAL`/`NONLOCAL`) + 32-bit Register VM compiler + disassembler.
  - `src/vm.hydro`: Register VM interpreter, Python 3 builtins, exception unwinding & traceback formatting.
  - **Never hand-edit generated `chai/*.asm` files** — edit `src/*.hydro`, run `make hydro`, and commit both.
- **Hand-written Sapphire**:
  - `chai/rt.asm`: 6-ABI runtime bridge (indirect callbacks, GP-clean IEEE-754 `f64` + `std/math/float64.asm` wrappers, `std/scan.asm` SIMD wrappers, hardware 128-bit `i48_mul_checked`).
  - `cli/chai.asm`: Cross-OS standalone CLI (`-c`, `-`, `<script.py>`, `--fuel`, `--max-memory`, `--disasm`, `--version`).

## Core Invariants (Never Violate)
1. **Zero globals / zero OS in `chai/`**: All mutable state lives inside caller-owned `VmState` (`CHAI_VM_SIZE = 768`, verified by `const assert(sizeof(VmState) <= 768)`).
2. **Dual-qNaN canonicalization**: Every `f64 -> Val` boundary MUST pass through `val_from_f64_bits()`, preserving `+qNaN` (`0x7FF8_0000_0000_0000`) and `-qNaN` (`0xFFF8_0000_0000_0000`) while guaranteeing no float ever collides with `TAG_BASE` (`0xFFF9_0000_0000_0000`). Always compare floats with **unsigned** `< TAG_BASE`.
3. **48-bit VA invariant**: `_add_segment` rejects any heap range exceeding `0x0001_0000_0000_0000` (or wrapping 64-bit address space) so 48-bit NaN-boxed pointers can never truncate on LA57/ARM64 TBI.
4. **Exact `i48` arithmetic**: Add/sub use `<< 16` signed 64-bit overflow detection; multiply uses `rt.i48_mul_checked` (hardware 128-bit multiply); floor `//` and `%` round toward `-inf` and guard `(-2^47) // -1` / `-(-2^47)` overflow.
5. **Unified numeric hashing**: `x == y => hash(x) == hash(y)` across `bool`, `int`, `float` via Python's Mersenne prime `M_61 = (1 << 61) - 1` (with `-1 -> -2`). Strings use per-VM seeded SipHash-1-3.
6. **Precise GC rooting**: Root all temporary GC values across any allocation via `gc_root_mark` / `gc_root_push` / `gc_root_restore`. Fuel (`STATUS_FUEL`) and OOM (`STATUS_OOM`) are uncatchable by Python `try/except`.
7. **No hardcoded struct offsets**: Use Hydro `offsetof(T, field)` + `const assert` in `.hydro` and symbolic `assert` in `.asm`.

## Build & Verification Commands
```bash
make hydro      # Recompile src/*.hydro -> chai/*.asm
make check      # Sapphire static contract verification across ABIs
make cli        # Build build/chai_a64 and build/chai_x64
make test       # Native core tests + differential CPython conformance (aapcs64 + qemu-x86_64)
make exe        # Build dual-arch freestanding strict-W^X EXE1 smoke binaries
```
