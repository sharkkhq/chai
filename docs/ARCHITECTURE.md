# Chai Architecture & Design Specification

This document records the core architectural decisions, tradeoffs, invariants, and milestone roadmap for **Chai**, synthesized from **Espresso** (JS) and **Kahlua** (Lua 5.5) on the **Sapphire** toolchain.

---

## 1. Design Principles

1. **Zero libc, zero OS, zero globals in core (`chai/`)**: Embedders supply a 768-byte `VmState`, an initial heap buffer, and optional OS hooks (`alloc_pages`, `free_pages`, `write`, `write_err`, `read_file`, `time`, `random`, `jit_write_begin`, `jit_seal`). Core builds cleanly into standalone OS CLIs and bare-metal strict-W^X `EXE1` binaries.
2. **No artificial caps**: All compiler and runtime structures (`AstArena`, bytecode, constants, operand/register stack, call frames, indent stack, lists, dicts, shadow root stack, GC gray stack, heap segments) grow dynamically. Optional embedder safety controls (`--fuel`, `--max-memory`) default to uncapped / explicit limits.
3. **Contract-proven dual-architecture**: Every hand-written Sapphire routine is verified by `sapphire check --contracts` across `sysv_x64`, `aapcs64`, `darwin_a64`, `darwin_x64`, `win64_x64`, and `win64_a64`. Every milestone is executed natively on `aapcs64` and under `qemu-x86_64` (`sysv_x64`).
4. **Minimal, clean, Python-faithful**: Adopt Espresso and Kahlua idioms only where they match Python semantics; avoid JS/Lua shortcuts that break Python corner cases.

---

## 2. Core Technical Decisions & Tradeoffs

### 2.1 Value Representation: 8-Byte NaN-Boxed `Val` (`u64`)
- **Choice**: 8-byte NaN-boxed `u64` (Espresso-inspired) with **signed 48-bit inline integers (`i48`)** instead of 16-byte tagged values (Kahlua) or 32-bit inline ints (Espresso).
- **Encoding**:
  - `v < 0xFFF9_0000_0000_0000` (unsigned): IEEE-754 `f64` (`float`). Every `f64 -> Val` boundary canonicalizes NaNs to `+qNaN` (`0x7FF8_0000_0000_0000`) or `-qNaN` (`0xFFF8_0000_0000_0000`), blocking negative-NaN tag forgery while preserving `math.copysign(1.0, -float('nan'))`.
  - `0xFFF9` (`TAG_SPECIAL`):
    - `+0`: `VAL_NONE`
    - `+1`: `VAL_NOT_IMPL`
    - `+2`: `VAL_FALSE`, `+3`: `VAL_TRUE` (contiguous even/odd pair: `(v & ~1) == VAL_FALSE`, `v & 1` extracts `0`/`1`)
    - `+4`: `VAL_ELLIPSIS`
    - `+5`: `VAL_UNBOUND` (uninitialized local/cell/deleted inline slot sentinel)
    - `+6`: `VAL_EXC` (internal exception propagation sentinel)
    - `+7`: `VAL_STOP_ITER` (fast iterator exhaustion sentinel)
  - `0xFFFA` (`TAG_SMALLINT`): signed 48-bit integer (`[-2^47, 2^47 - 1]`).
  - `0xFFFB` (`TAG_STR`): 48-bit `*PyStr`.
  - `0xFFFC` (`TAG_BIGINT`): 48-bit `*PyBigInt` (normalized invariant: never holds a value that fits in `i48`).
  - `0xFFFD` (`TAG_OBJ`): 48-bit `*PyObj` (unified heap object with `GcHdr` + object kind / `PyType`).
  - `0xFFFE` (`TAG_INTERNAL`): 48-bit internal GC pointers (`PyCode`, `PyCell`, etc.) for shadow rooting.
- **Tradeoffs**:
  - *Pro*: Halves memory bandwidth vs 16-byte values across `list`, `tuple`, `dict`, `vm.stack`, and inline slots; `i48` avoids heap allocation for integers up to $\pm 1.4 \times 10^{14}$ and fits strictly below `M_61 = 2^61 - 1` so `hash(i48)` is `O(1)` (`n`, with `-1 -> -2`).
  - *Con*: Requires 48-bit VA guard in `_add_segment` (`base + size <= 1 << 48`), exact `<< 16` add/sub overflow checks, and hardware 128-bit `i48_mul_checked` (since `i48 * i48` reaches `2^94`). All three are enforced in `core.hydro` and `chai/rt.asm`.

### 2.2 Virtual Machine: 32-Bit Fixed-Width Register VM
- **Choice**: 32-bit Register VM (Kahlua-style `iABC`, `iABx`, `iAsBx`, `isJ`) with `OP_EXT` widening prefix, immutable `PyCodeImm` / mutable `PyCode` split, and CPython 3.11-style zero-cost exception table.
- **Tradeoffs**:
  - *Pro*: 2–3× fewer instruction dispatches than a stack VM; direct virtual-register mapping makes the Tier-1 JIT and OSR dramatically simpler; immutable `PyCodeImm` supports zero-copy read-only `CBC1` bytecode sharing across VMs; zero-cost exception table allows JIT-compiling functions containing `try/except`/`with` (happy path runs native, raising deopts to interpreter at raising PC).
  - *Con*: Compiler manages register allocation and left-to-right Python evaluation ordering explicitly; `OP_EXT` handles frames exceeding 255 registers or 65,535 constants.

### 2.3 Strings, Dicts, Hashing & Object Model
- **Strings (`PyStr`)**: PEP 393 compact storage (kind = ASCII / Latin-1 / UCS-2 / UCS-4, 1/2/4 bytes per codepoint) with inline storage for short strings (`<= 48` bytes), O(1) `len(s)` and `s[i]`, cached SipHash-1-3 (per-VM 128-bit key), and weak interning for identifiers/small strings.
- **Dicts (`PyDict`)**: PEP 412 compact insertion-ordered hash table (sparse `indices` table + dense `entries` array of `(hash, key, val)`), preserving insertion order in O(1) amortized time with tombstone compaction on resize.
- **Object Model (M2)**: Per-`PyType` unique `inst_shape` transition tree + `INLINE_SLOTS = 8` + 4-way `AttrIC` PIC + global `type_epoch`. Data descriptors override instance slots (validated on IC miss); `del obj.x` writes `VAL_UNBOUND` (checked on fast path); touching `obj.__dict__` or `obj.__class__` materializes a real `PyDict`; dunder lookups always consult `type(obj).__mro__`.

### 2.4 Allocator & Garbage Collector
- **Allocator**: Espresso-style segmented boundary-tag allocator with 16-byte headers, O(1) bitmask small free bins (`<= 256B`), bump-pointer tail cursor, immediate coalescing, and pluggable `alloc_pages_fn`/`free_pages_fn` growth.
- **GC**: Stop-the-world tri-color mark-sweep with explicit shadow root stack (`gc_root_mark`/`push`/`restore`) and an off-heap growable gray stack (avoiding an 8-byte per-object `gray_next` field and avoiding write-barrier overhead across the interpreter and JIT).
- **Python Resource & Finalizer Safety (M3)**: Dedicated `weak_list` (no full-heap weak scan), `finalizer_list` for PEP 442 `__del__` (marking finalizable objects alive and draining `__del__` at bytecode safepoints, never inside `gc_sweep`), plus `open_handle_debt` / `EMFILE` retry-after-GC in host I/O wrappers.

### 2.5 Tasteful Dual-Arch W^X JIT (M4)
- Dual-arch `src/jit_a64.hydro` + `src/jit_x64.hydro` + `chai/jit_rt.asm` backed by a bounded LRU W^X code-cache slab via Sapphire `std/os/vm.asm` (`jit_alloc`, `jit_write_begin`, `jit_seal`, `jit_free` across Linux, macOS Apple Silicon, and Windows).
- Inline `i48` and `f64` fast paths, counted `for i in range(...)` GPR loop pinning, inline 4-way `AttrIC` / `LOAD_METHOD`, direct JIT-to-JIT & self-recursive calls with lazy frame materialization and C-stack guard, OSR at loop backedges with 3-strike deopt blacklisting, and compile-time verified `offsetof()` struct offsets.

### 2.6 Full Stdlib Gamut Strategy
- **Native Hydro/Sapphire accelerator modules**: `builtins`, `sys`, `math`, `cmath`, `os`, `_io`/`io`, `time`, `json` (SIMD-accelerated via `std/simd/scan.asm`), `_re` (hybrid `std/regex.asm` Lazy DFA + backtracking NFA fallback), `struct`, `hashlib`, `zlib`, `binascii`, `itertools`, `functools`, `_collections`, `heapq`, `bisect`, `array`, `_random`, `socket`, `select`, `subprocess`, `gc`, `weakref`, `operator`, `unicodedata`, `datetime`.
- **Frozen pure-Python stdlib modules**: Higher-level modules (`pathlib`, `dataclasses`, `enum`, `abc`, `typing`, `contextlib`, `argparse`, `copy`, `pprint`, `textwrap`, `csv`, `configparser`, `base64`, `uuid`, `fractions`, `statistics`, `difflib`, `fnmatch`, `glob`, `shutil`, `tempfile`, `unittest`, `logging`, `inspect`, `urllib`, `http`, `html`, `email`, `asyncio`, `importlib`) compiled to `CBC1` and embedded in `.rodata` for zero-dependency single-binary execution.

---

## 3. Milestone Roadmap

- **Milestone 0 (Scaffold & Dual-Arch End-to-End Vertical Slice)**:
  - Repo setup, `Makefile`, `sapphire.toml`, `chai/lib.asm`, `chai/rt.asm`, `src/{core,lexer,parser,comp,vm}.hydro`, `cli/chai.asm`.
  - Working Python 3 core: `None`, `bool`, `i48` `int`, `float`, `str`, `list`, `tuple`, `dict`, `range`, floor `//`/`%`, chained comparisons/assignments, slicing, `if/elif/else`, `while`, `for`, `break`/`continue`/`else`, `def` (defaults, closures/`nonlocal`/`global`, `lambda`), core builtins (`print`, `len`, `range`, `int`, `float`, `str`, `bool`, `list`, `tuple`, `dict`, `abs`, `min`, `max`, `sum`, `type`, `isinstance`, `ord`, `chr`, `repr`, `hash`, `id`, `enumerate`, `zip`, `reversed`, `sorted`), `--disasm`, `--fuel`, `--max-memory`.
  - Verification gate: 6-ABI contract checks, native `aapcs64` + `qemu-x86_64` unit & CPython differential conformance tests, dual-arch pruned `EXE1` smoke build.
- **Milestone 1 (Arbitrary-Precision Numbers, Strings & Containers)**:
  - `PyBigInt` (seamless `i48 <-> BigInt` promotion/demotion, exact `M_61` hash), full PEP 393 Unicode strings, f-strings, `%`/`.format()`, `bytes`/`bytearray`, `set`/`frozenset`, PEP 709 inlined comprehensions, `*args`/`**kwargs` & `CALL_KW`.
- **Milestone 2 (Full Object Model & Exception System)**:
  - `PyType`, C3 MRO, metaclasses, `ShapeTable` inline slots + `AttrIC` + `type_epoch`, descriptors (`@property`, `classmethod`, `staticmethod`, `super()`), full dunder protocols, `try/except/else/finally`, exception chaining (`__context__`/`__cause__`), `with` context managers, `match`/`case`.
- **Milestone 3 (Generators, Async, Modules, `CBC1` & Core Stdlib)**:
  - Detachable generator/coroutine frames (`yield`/`yield from`/`async`/`await`), PEP 442 `__del__` + `weakref` + `EMFILE` retry, module/package import system (`-m`, `sys.path`), `CBC1` bytecode serializer/verifier, frozen `.rodata` stdlib + native OS/I/O/JSON/Regex/Math/Collections/Itertools/Struct/Hashlib modules.
- **Milestone 4 (Hand-Written Hot Loop `vm_loop.asm` & Dual-Arch W^X JIT)**:
  - Register-pinned threaded `chai/vm_loop.asm`, bounded LRU W^X slab, `src/jit_a64.hydro` + `src/jit_x64.hydro`, OSR, GPR loop pinning, inline `f64` + `AttrIC`, and cross-runtime benchmark suite vs CPython 3.
- **Milestone 5 (Full Stdlib Gamut, CPython Regression Suite & Polish)**:
  - Broad stdlib coverage, CPython test suite differential runs, packaging/venv ergonomics, adversarial security & fuzz audits.
