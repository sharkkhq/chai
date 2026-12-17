#!/usr/bin/env python3
"""Differential conformance test suite comparing Chai byte-for-byte against host CPython 3."""

import argparse
import os
import subprocess
import sys
import tempfile

TESTS = [
    ("arith_basic", """
print(1 + 2, 10 - 3, 6 * 7, 7 / 2)
print(7 // 2, 7 % 2)
print(-7 // 2, -7 % 2)
print(7 // -2, 7 % -2)
print(-7 // -2, -7 % -2)
print(2 ** 3 ** 2, -2 ** 2, 2 ** 0, 0 ** 0)
print(1 << 10, 1024 >> 3, 0xFF & 0x0F, 0xF0 | 0x0F, 0xFF ^ 0xAA, ~0, ~42)
print(divmod(-7, 2), divmod(7, -2), pow(2, 10, 1000))
print(abs(-42), abs(-3.5), round(2.5), round(3.5), round(-2.5))
"""),

    ("floats_and_nan", """
print(0.1, 1.0, -0.0, 0.5 + 0.25, 1.5 * 2)
print(-7.0 // 2.0, -7.0 % 2.0, 7.0 // -2.0, 7.0 % -2.0)
print(-0.0 == 0.0, -0.0 == 0, 0 == False, 1 == 1.0, 1 == True, True == 1.0)
print(True is 1, False is 0, None is None)
nan = float('nan')
print(nan == nan, nan != nan, nan < 1, nan > 1, nan <= 1, nan >= 1)
print(nan in [nan], bool(nan), bool(-0.0), bool(0.0))
inf = float('inf')
ninf = float('-inf')
print(inf, ninf, inf > 1000000, ninf < -1000000)
"""),

    ("int_bases_and_conv", """
print(0xff, 0o77, 0b101010, 1_000_000)
print(int("42"), int(" -123 "), int("ff", 16), int("0b1011", 0))
print(hex(255), hex(-16), bin(42), oct(63))
print(float("3.14"), float("-2.5e2"), int(3.9), int(-3.9))
print(bool(0), bool(1), bool(""), bool("a"), bool([]), bool([0]), bool({}), bool({1: 2}))
"""),

    ("control_flow_and_indent", """
def classify(n):
    if n < 0:
        return "neg"
    elif n == 0:
        return "zero"
    elif n < 10:
        return "small"
    else:
        return "big"

print([classify(x) for x in [-5, 0, 3, 42]])

# while/else and for/else with break & normal completion
res = []
i = 0
while i < 5:
    i += 1
    if i == 3:
        continue
    res.append(i)
else:
    res.append(99)
print(res)

for x in range(5):
    if x == 2:
        break
else:
    print("should not print")
print("after break", x)

for y in range(3):
    pass
else:
    print("for-else ran", y)

# Implicit line joining & single-line suites
total = (1 +
         2 +
         3)
if total == 6: a = 10; b = 20
print(total, a, b)
"""),

    ("bool_short_circuit_and_ternary", """
log = []
def f(name, val):
    log.append(name)
    return val

print(f("a", 0) and f("b", 1))
print(f("c", 2) and f("d", 3))
print(f("e", 4) or f("f", 5))
print(f("g", 0) or f("h", 6))
print(log)
print("yes" if 2 + 2 == 4 else "no")
print("yes" if 0 else "no")
"""),

    ("chained_cmp_assign_eval_order", """
log = []
def rec(tag, val):
    log.append(tag)
    return val

# Chained comparison evaluates middle operand ONCE and short-circuits
print(rec("a", 1) < rec("b", 2) < rec("c", 3))
print(log)
log.clear()
print(rec("a", 5) < rec("b", 2) < rec("c", 3))
print(log)

# Chained assignment evaluates RHS once, assigns left-to-right
log.clear()
arr = [0, 0, 0]
def idx(tag, i):
    log.append(tag)
    return i

arr[idx("L1", 0)] = arr[idx("L2", 1)] = rec("RHS", 77)
print(arr, log)

# Augmented assignment evaluates target index ONCE
log.clear()
arr[idx("AUG", 2)] += 5
print(arr, log)
"""),

    ("unpacking_and_swap", """
a, b = 10, 20
a, b = b, a
print(a, b)
x, (y, z) = [1, (2, 3)]
print(x, y, z)
pairs = [(1, "a"), (2, "b"), (3, "c")]
out = []
for k, v in pairs:
    out.append(v + str(k))
print(out)
"""),

    ("functions_defaults_varargs_recursion", """
def fib(n):
    if n < 2:
        return n
    return fib(n - 1) + fib(n - 2)
print(fib(15))

def greet(who, punct="!", times=1):
    return (who + punct) * times
print(greet("hi"), greet("hi", "?"), greet("yo", ".", 3))

# Default evaluated ONCE at def time
def accum(v, box=[]):
    box.append(v)
    return box
print(accum(1))
print(accum(2))

# *args varargs
def collect(first, *rest):
    return (first, rest)
print(collect(1), collect(1, 2, 3, 4))

# Lambdas
sq = lambda x: x * x
add = lambda a, b=10: a + b
print(sq(9), add(5), add(5, 7))
"""),

    ("closures_nonlocal_global", """
def make_counter(start):
    n = start
    def inc(step=1):
        nonlocal n
        n += step
        return n
    return inc

c1 = make_counter(10)
c2 = make_counter(100)
print(c1(), c1(5), c2(), c1())

# 3-level nested closure
def outer(x):
    def mid(y):
        def inner(z):
            return x * 100 + y * 10 + z
        return inner
    return mid
print(outer(3)(4)(5))

# global mutation
G = 1
def bump():
    global G
    G += 41
bump()
print(G)
"""),

    ("lists_and_slices", """
a = [10, 20, 30, 40, 50]
print(a[0], a[-1], a[1:4], a[:3], a[2:], a[::2], a[::-1], a[4:1:-1])
a.append(60)
print(a.pop(), a.pop(1), a)
a.insert(1, 99)
a.extend([1, 2])
print(a, a.index(99), a.count(1))
b = a.copy()
b.sort()
print("sorted:", b)
b.reverse()
print("rev:", b)
del b[0]
print("del0:", b, [1, 2] + [3, 4], [7, 8] * 3)
print([1, 2] < [1, 3], [1, 2] < [1, 2, 0], [1, 2] == [1, 2])
"""),

    ("tuples_and_ranges", """
t = (1, 2, 3, 2)
print((), (42,), t, t[1:-1], t[::-1], t.count(2), t.index(3), (1,) + (2, 3))
r = range(2, 12, 3)
print(r, len(r), list(r), list(reversed(r)), 5 in r, 6 in r, r[2], r[-1])
r2 = range(10, 0, -2)
print(list(r2), 4 in r2, 3 in r2, len(r2))
print(range(0, 5) == range(0, 5), range(0, 0) == range(5, 5))
"""),

    ("dicts_pep412_and_methods", """
d = {"b": 2, "a": 1, "c": 3}
print(d, len(d), "a" in d, "z" not in d)
print(list(d.keys()), list(d.values()), list(d.items()))
print(d.get("a"), d.get("missing"), d.get("missing", 99))
print(d.pop("a"), d.pop("missing", -1), d)
d["d"] = 4
d2 = d.copy()
d2.update({"e": 5, "b": 20})
print(d, d2)

# Numeric key equivalence preserves original key
nd = {}
nd[1] = "int"
nd[1.0] = "float"
nd[True] = "bool"
print(len(nd), nd[1], nd[1.0], nd[True], list(nd.keys()))

# Resize + delete stress preserving insertion order
big = {}
for i in range(120):
    big[i] = i * i
for i in range(0, 120, 2):
    del big[i]
print(len(big), big[1], big[119], list(big.keys())[:5])
"""),

    ("strings_and_methods", """
s = "Hello, " "World!"
print(s, len(s), s[0], s[-1], s[7:12], s[::-1])
print(s.upper(), s.lower(), "  hi\\t\\n ".strip())
print("a,b,c".split(","), "  one   two\\tthree ".split())
print("-".join(["x", "y", "z"]))
print("banana".replace("a", "o"), "banana".find("na"), "banana".count("na"))
print("hello".startswith("he"), "hello".endswith("lo"))
print("12345".isdigit(), "12a".isdigit(), "abc".isalpha(), "ab1".isalpha())
print("lo" in "hello", "xy" not in "hello", "ab" * 3)
print(ord("A"), chr(65), repr("a'b"), repr("hi\\n"))
print(r"raw\\nstr")
multi = \"\"\"line1
line2\"\"\"
print(multi)
"""),

    ("comprehensions_and_builtins", """
print([x * x for x in range(8) if x % 2 == 0])
print([(i, v) for i, v in enumerate(["a", "b", "c"], 1)])
print(list(zip([1, 2, 3], ["x", "y"])))
print(sum(range(1, 101)), min(5, 2, 9), max([3, 7, 1]))
print(any([0, "", 3]), any([0, False]), all([1, "x", True]), all([1, 0]))
print(sorted([5, 1, 4, 2, 8, 5, 3]))
print(isinstance(True, int), isinstance(True, bool), isinstance(1, bool))
print(isinstance("hi", str), isinstance([1], list), callable(len), callable(42))
it = iter([10, 20])
print(next(it), next(it), next(it, "done"))
"""),

    ("exceptions_try_except_finally", """
out = []
try:
    x = 1 / 0
except ZeroDivisionError as e:
    out.append("zdiv")
finally:
    out.append("fin1")

# Verify `e` was deleted after except block
try:
    print(e)
except NameError:
    out.append("e_deleted")
except UnboundLocalError:
    out.append("e_deleted")

# Try-else runs only when no exception
try:
    v = 42
except ValueError:
    out.append("bad")
else:
    out.append(v)
finally:
    out.append("fin2")

# Tuple of exception types & cross-frame unwinding
def boom(kind):
    if kind == 1:
        raise ValueError("bad val")
    if kind == 2:
        d = {}
        return d["nope"]
    assert False, "assert failed"

for k in [1, 2, 3]:
    try:
        boom(k)
    except (ValueError, KeyError) as err:
        out.append("caught:" + str(err))
    except AssertionError as err:
        out.append("assert:" + str(err))

# Re-raise
try:
    try:
        raise TypeError("inner")
    except TypeError:
        out.append("saw_type")
        raise
except Exception as ex:
    out.append("outer:" + str(ex))

print(out)
"""),

    ("gc_stress_runtime", """
# Allocate thousands of lists/dicts/strings to trigger multiple GC cycles
acc = 0
for i in range(600):
    d = {"k": "val_" + str(i), "n": [i, i + 1, i + 2]}
    acc += d["n"][1]
print(acc)
"""),

    ("audit_regressions", """
# 1. PyRange equality & hash invariant
r1 = range(0, 1, 1)
r2 = range(0, 2, 2)
r3 = range(0, 0, 1)
r4 = range(5, 5, 3)
print(r1 == r2, hash(r1) == hash(r2), r3 == r4, hash(r3) == hash(r4))
rd = {r1: "hit", r3: "empty"}
print(rd[r2], rd[r4])

# 2. dict.update(d) self-update (must not UAF!)
sd = dict([(i, i) for i in range(30)])
for i in range(0, 30, 2):
    del sd[i]
sd.update(sd)
print(len(sd), sd[1], sd[29])

# 3. List comprehension variable isolation (PEP 709)
x = 999
def comp_test():
    res = [y * 2 for y in range(4)]
    return res
print(comp_test(), [x + 1 for x in range(3)], x)
try:
    print(y)
except NameError:
    print("y_isolated")

# 4. try/finally on return, break, continue
flog = []
def fin_ret():
    try:
        return 42
    finally:
        flog.append("ret_fin")
print(fin_ret())

for i in range(5):
    try:
        if i == 1:
            continue
        if i == 3:
            break
        flog.append("body_" + str(i))
    finally:
        flog.append("loop_fin_" + str(i))
print(flog)

# 5. Nested try/except inside finally must preserve outer exception!
def nested_fin():
    try:
        1 / 0
    finally:
        try:
            int("bad")
        except ValueError:
            pass
try:
    nested_fin()
except ZeroDivisionError:
    print("outer_zdiv_preserved")

# 6. Non-exception type in except must raise TypeError
try:
    try:
        1 / 0
    except 123:
        pass
except TypeError:
    print("bad_except_type")

# 7. Exact I48_MIN literal & int() parsing
print(-140737488355328, int("-140737488355328"))
"""),

    ("bigint_arbitrary_precision", """
# Arbitrary-precision literals, arithmetic & demotion back to i48
big = 18446744073709551616
print(big, int("18446744073709551616"), 0x10000000000000000, round(1e20))
print((1 << 100) - (1 << 100), (1 << 100) - ((1 << 100) - 42))
print(-(-140737488355328), abs(-140737488355328))

# Factorial(100) & 2**200
f = 1
for i in range(1, 101):
    f *= i
print(f)
print(2 ** 200)

# Multi-limb Knuth divmod across all 4 sign quadrants
a = 10 ** 40 + 7
b = 10 ** 25 + 3
print(a // b, a % b, divmod(a, b))
print((-a) // b, (-a) % b)
print(a // (-b), a % (-b))
print((-a) // (-b), (-a) % (-b))
# Verify exact identity: q * b + r == a
for x in [a, -a]:
    for y in [b, -b]:
        assert (x // y) * y + (x % y) == x

# Shifts & two's-complement negative bitwise ops
x = -(1 << 80) - 5
y = (1 << 70) + 3
print(x & y, x | y, x ^ y, ~x, x >> 1, x >> 81, y << 40)

# Exact BigInt vs float comparison & M_61 unified hash
p53 = 1 << 53
print(p53 + 1 > float(p53), p53 == float(p53), p53 + 1 == float(p53))
p100 = 1 << 100
print(p100 == float(p100), hash(p100) == hash(float(p100)))
d = {p100: "exact"}
print(d[float(p100)])

# Arbitrary-precision pow(a, b, m), hex/bin/oct, int(1e50), float(bigint)
print(pow(3, 123456, 10 ** 30 + 7))
print(hex(1 << 80), oct(-(1 << 65)), bin((1 << 70) + 5))
print(int(1e40), float(10 ** 30), isinstance(p100, int), type(p100))
"""),

    ("sets_frozensets_and_comps", """
s = {1, 2, 3, 2, 1}
print(len(s), 2 in s, 9 not in s, sorted(s))
s.add(4)
s.discard(99)
s.remove(1)
print(sorted(s))
a = {1, 2, 3}
b = {2, 3, 4}
print(sorted(a | b), sorted(a & b), sorted(a - b), sorted(a ^ b))
print(a <= a, a < a, {1, 2} < a, a >= {2, 3}, a > {2, 3}, a.isdisjoint({5, 6}), a.isdisjoint({3, 6}))
fs1 = frozenset([1, 2, 3])
fs2 = frozenset([3, 2, 1])
print(fs1 == fs2, fs1 == a, hash(fs1) == hash(fs2), type(s), type(fs1))
d = {fs1: "frozen_key"}
print(d[fs2])

# Set & dict comprehensions with PEP 709 isolation
k = "outer"
sc = {x % 4 for x in range(10) if x != 5}
dc = {k: k * k for k in range(5) if k % 2 == 1}
print(sorted(sc), dc, k)
"""),

    ("bytes_and_bytearray", """
b = b"hello" b" world"
print(b, len(b), b[0], b[-1], b[0:5], b[::-1], 104 in b, b"wor" in b, b"xyz" not in b)
print(b.upper(), b.lower(), b.startswith(b"hel"), b.endswith(b"rld"), b.find(b"lo"))
print(b.split(), b",".join([b"a", b"b", b"c"]), b.hex(), b.decode())
print("caf".encode(), bytes(3), bytes([65, 66, 67]), b"ab" * 3, b"x" + b"y")
print(b"abc" == bytearray(b"abc"), b"abc" == "abc", b"abc" < b"abd")
bd = {b"k1": 100, b"k2": 200}
print(bd[b"k1"], bd[b"k2"])

ba = bytearray(b"abc")
ba[0] = 65
ba.append(100)
ba.extend([101, 102])
print(ba, ba.pop(), ba.pop(1), list(ba), type(b), type(ba))
"""),

    ("unicode_fstrings_and_formatting", r"""
# UTF-8 codepoint indexing, slicing, iteration, ord/chr, \u/\U escapes
u = "caf\u00e9\U0001f40d"
print(len(u), u[0], u[3], u[-1], u[::-1], list(u))
print(ord(u[3]), ord(u[-1]), chr(0xe9), chr(0x1f40d))
print(u.encode().decode() == u)

# f-strings: expressions, !r/!s, specs, {{}}, f"{x=}", nested quotes
name = "Chai"
x = 42
pi = 3.1415926
d = {"k": 7}
print(f"Hello, {name}! x={x}, x+1={x + 1}, d={d['k']}")
print(f"{name!r} {name!s} {{braces}} {x=}")
print(f"{x:05d} {x:#x} {x:X} {x:b} {x:o} {1234567:,}")
print(f"{pi:.2f} {pi:>8.2f} {name:<8}| {name:^8}| {name:*^8}|")
print("part1 " f"part2={x}")

# str.format()
print("{} + {} = {}".format(2, 3, 5))
print("{1} before {0}, repr={0!r}, num={2:04d}, flt={3:.3f}".format("a", "b", 7, 1.5))

# % printf-style formatting
print("%s=%d (%.2f) %04x %X %% %r" % ("val", 255, 3.14159, 26, 26, "hi"))
print("%-6s|%6d" % ("ok", 9))
print("%(who)s: %(score)d" % {"who": "Chai", "score": 100})
"""),

    ("kwargs_call_ex_and_multiclause_comp", r"""
# Full def signature: pos, defaults, *args, kwonly, kwdefaults, **kwargs
def full(a, b=10, *args, c, d=20, **kwargs):
    return (a, b, args, c, d, kwargs)

print(full(1, c=3))
print(full(1, 2, 3, 4, c=5, d=6, x=7, y=8))
print(full(b=2, a=1, c=3, extra="ok"))

# Bare '*' keyword-only separator
def kwonly_fn(x, *, scale=2, offset=0):
    return x * scale + offset
print(kwonly_fn(5), kwonly_fn(5, offset=1, scale=3))

# Call-site *args & **kwargs unpacking (CALL_EX)
pos = [1, 2, 3, 4]
kw = {"c": 9, "z": 99}
print(full(*pos, **kw))
print(kwonly_fn(*(10,), **{"scale": 4, "offset": -1}))

# Error cases on bad kwargs
for bad in [
    lambda: full(1),
    lambda: full(1, a=2, c=3),
    lambda: kwonly_fn(1, nope=2),
]:
    try:
        bad()
        print("UNEXPECTED")
    except TypeError:
        print("type_err_ok")

# Builtins with kwargs & re-entrant Python key=fn callbacks
print("a", "b", "c", sep="-", end="!\n")
words = ["pear", "fig", "apple", "kiwi", "banana"]
print(sorted(words, key=len))
print(sorted(words, key=len, reverse=True))
nums = [-5, 2, -1, 4, -3]
nums.sort(key=lambda v: v * v)
print(nums)
print(min(words, key=len), max(words, key=len), min([], default="empty"))
print(dict(a=1, b=2), int("ff", base=16), list(enumerate(["x", "y"], start=10)))
print("{who} v{ver:.1f}".format(who="Chai", ver=1.0))

# Exception inside re-entrant key=fn caught by outer try/except
def bad_key(x):
    if x == 3:
        raise ValueError("boom3")
    return x
try:
    sorted([1, 2, 3, 4], key=bad_key)
except ValueError as e:
    print("caught_key_exc:", e)

# Multi-clause list, set & dict comprehensions
grid = [(x, y) for x in range(3) for y in range(3) if x != y if (x + y) % 2 == 1]
print(grid)
sgrid = {x * 10 + y for x in range(1, 3) for y in range(1, 4) if y != 2}
print(sorted(sgrid))
dgrid = {(x, y): x * y for x in range(1, 3) for y in range(1, 3)}
print(dgrid)
"""),

    ("m1_audit_regressions", r"""
# 1. bytearray self-extend (must not SIGSEGV / infinite loop)
ba = bytearray(b"ab")
ba.extend(ba)
print(ba)

# 2. BigInt GC rooting stress under divmod & pow(a, e, m)
def stress_bi():
    x = (1 << 200) + 123456789
    y = (1 << 100) + 987654321
    acc = 0
    for i in range(200):
        q, r = divmod(x, y)
        p = pow(y, 65537, x)
        acc = (acc + q + r + p) & ((1 << 128) - 1)
    return acc
print(stress_bi())

# 3. UTF-8 codepoint str.find() & str.count("")
s = "a\u00e9b\U0001f680c"
print(s.find("b"), s.find("\U0001f680"), "\u00e9\u00e9a".find("a"), s.count(""))

# 4. f-string nested format spec, escapes, !a, UTF-8 fill char
w = 3
print(f"{1+2:0{w}d}", f"\x41{1}", f"\u0041{2}", f"{'\u00e9'!a}", f"{'a':\u00e9>4}")

# 5. BigInt true division >= 2^1024
print((1 << 1024) / (1 << 1024), (1 << 1200) / (1 << 1198))

# 6. Duplicate kwargs after **mapping
def f2(a, b=2):
    return a + b
try:
    f2(**{"a": 1}, a=2)
    print("UNEXPECTED")
except TypeError:
    print("dup_kw_ok")

# 7. % formatting & format spec edge cases
print("%0+5d" % 42, "%.3d" % 5, f"{1.5:.2e}", f"{float('inf'):F}", f"{1e20:,}")
for bad_fn in [
    lambda: "%c" % "ab",
    lambda: "hello" % 1,
    lambda: f"{42:s}",
    lambda: f"{1:z}",
    lambda: "{} {0}".format(1, 2),
    lambda: "{!x}".format(1),
]:
    try:
        bad_fn()
        print("UNEXPECTED")
    except (TypeError, ValueError):
        print("fmt_err_ok")
print("{:{w}}".format(7, w=4), "{!a}".format("\u00e9"))
"""),

    ("classes_mro_shapes_and_super", r"""
class A:
    kind = "A"
    def __init__(self, x):
        self.x = x
    def who(self):
        return f"A({self.x})"

class B(A):
    def who(self):
        return "B->" + super().who()

class C(A):
    def who(self):
        return "C->" + super().who()

class D(B, C):
    def who(self):
        return "D->" + super().who()

d = D(42)
print(d.who(), d.kind, isinstance(d, A), isinstance(d, B), issubclass(D, A), issubclass(B, C))
print([t.__name__ for t in D.__mro__])

# Inline slots (>8 attrs spilling seamlessly to live __dict__) & del exposing class attr
d.kind = "inst_kind"
print(d.kind)
del d.kind
print(d.kind)
for i in range(12):
    setattr(d, f"f{i}", i * 10)
print(d.f0, d.f7, d.f11, len(vars(d)), hasattr(d, "f5"), hasattr(d, "nope"), getattr(d, "nope", -1))
d.__dict__["f0"] = 999
print(d.f0)

# Dynamic type() creation & inconsistent MRO check
Dyn = type("Dyn", (A,), {"tag": 77})
dy = Dyn(5)
print(dy.who(), dy.tag, type(dy).__name__)

try:
    class Bad(A, B):
        pass
    print("UNEXPECTED")
except TypeError:
    print("bad_mro_ok")
"""),

    ("descriptors_decorators_and_dunders", r"""
# @property with setter/deleter, @classmethod, @staticmethod, custom data descriptor
class Logged:
    def __init__(self, name):
        self.name = name
    def __get__(self, obj, owner):
        if obj is None:
            return self
        return obj.__dict__.get("_" + self.name, 0)
    def __set__(self, obj, val):
        obj.__dict__["_" + self.name] = val * 2

class Vec:
    scaled = Logged("scaled")
    def __init__(self, x, y):
        self._x = x
        self._y = y
    @property
    def x(self):
        return self._x
    @x.setter
    def x(self, v):
        self._x = v
    @classmethod
    def zero(cls):
        return cls(0, 0)
    @staticmethod
    def dot(a, b):
        return a._x * b._x + a._y * b._y
    def __repr__(self):
        return f"Vec({self._x}, {self._y})"
    def __add__(self, other):
        if isinstance(other, Vec):
            return Vec(self._x + other._x, self._y + other._y)
        return NotImplemented
    def __rmul__(self, k):
        return Vec(self._x * k, self._y * k)
    def __neg__(self):
        return Vec(-self._x, -self._y)
    def __abs__(self):
        return self._x * self._x + self._y * self._y
    def __eq__(self, other):
        if isinstance(other, Vec):
            return self._x == other._x and self._y == other._y
        return NotImplemented
    def __lt__(self, other):
        return abs(self) < abs(other)
    def __bool__(self):
        return self._x != 0 or self._y != 0
    def __len__(self):
        return 2
    def __getitem__(self, i):
        return self._x if i == 0 else self._y
    def __call__(self, s):
        return Vec(self._x * s, self._y * s)

v1 = Vec(1, 2)
v2 = Vec(3, 4)
v1.x = 10
v1.scaled = 7
print(v1, v1.x, v1.scaled, Vec.zero(), Vec.dot(v1, v2))
print(v1 + v2, 3 * v2, -v2, abs(v2), v2(5), len(v2), v2[0], v2[1])
print(bool(Vec.zero()), bool(v2), v2 == Vec(3, 4), v2 != v1, v2 < v1)

# Custom iterator protocol (__iter__ / __next__) & decorators
class CountDown:
    def __init__(self, n):
        self.n = n
    def __iter__(self):
        return self
    def __next__(self):
        if self.n <= 0:
            raise StopIteration
        self.n -= 1
        return self.n + 1

print(list(CountDown(4)), sum(CountDown(5)))

# Decorators bottom-up order
dlog = []
def dec(tag):
    dlog.append("make_" + tag)
    def wrap(fn):
        dlog.append("apply_" + tag)
        def inner(x):
            return fn(x) + ":" + tag
        return inner
    return wrap

@dec("outer")
@dec("inner")
def greet(name):
    return name

print(greet("Chai"), dlog)
"""),

    ("with_context_managers_and_custom_exc", r"""
log = []
class CM:
    def __init__(self, name, suppress=False):
        self.name = name
        self.suppress = suppress
    def __enter__(self):
        log.append("enter_" + self.name)
        return self.name.upper()
    def __exit__(self, et, ev, tb):
        log.append("exit_" + self.name + "_" + ("none" if et is None else et.__name__))
        return self.suppress

# Normal multi-item with
with CM("a") as a, CM("b") as b:
    log.append(a + b)

# Return inside with still runs __exit__!
def ret_in_with():
    with CM("ret") as r:
        log.append("body_" + r)
        return 123
print(ret_in_with())

# Exception suppression vs propagation
with CM("sup", suppress=True):
    raise ValueError("ignored")
log.append("after_sup")

class CustomErr(ValueError):
    pass

try:
    with CM("prop", suppress=False):
        raise CustomErr("bad") from KeyError("root")
except ValueError as e:
    log.append("caught_" + type(e).__name__ + "_" + str(e) + "_from_" + type(e.__cause__).__name__)

print(log)
print(Ellipsis, NotImplemented)
"""),

    ("match_case_and_walrus", r"""
# Soft keyword safety: `match` and `case` still work as normal identifiers!
match = 10
case = 20
print(match + case)

# Walrus operator :=
nums = [1, 2, 3, 4, 5]
if (n := len(nums)) > 3:
    print("walrus_if", n)
doubled = [y for x in nums if (y := x * 2) > 4]
print(doubled)

class Point:
    __match_args__ = ("x", "y")
    def __init__(self, x, y):
        self.x = x
        self.y = y

def classify(v):
    match v:
        case None:
            return "none"
        case True | False as b:
            return f"bool:{b}"
        case 0:
            return "zero"
        case int(n) if n < 0:
            return f"neg:{n}"
        case [first, *mid, last]:
            return f"seq:{first}:{mid}:{last}"
        case {"op": "add", "a": a, "b": b, **rest}:
            return f"add:{a+b}:{rest}"
        case Point(0, y):
            return f"y_axis:{y}"
        case Point(x, y) if x == y:
            return f"diag:{x}"
        case Point(x=px, y=py):
            return f"pt:{px},{py}"
        case _:
            return "other"

samples = [
    None,
    True,
    0,
    -7,
    [1, 2, 3, 4],
    (10, 20),
    {"op": "add", "a": 3, "b": 4, "extra": 9},
    Point(0, 5),
    Point(3, 3),
    Point(2, 9),
    "fallback",
]
print([classify(s) for s in samples])
"""),

    ("m2_audit_regressions", r"""
# 1. Self-referential list repr & equality (no SIGSEGV!)
a = []; a.append(a)
b = []; b.append(b)
print(repr(a))
try:
    _ = (a == b)
except RecursionError:
    print("self_eq_rec_ok")

# 2. 3-arg type() rejects non-type bases (no SIGSEGV!)
try:
    type("X", (123,), {})
except TypeError:
    print("type_bad_base_ok")

# 3. Custom __hash__ & __eq__ in dict/set + unhashable enforcement
class Key:
    def __init__(self, v): self.v = v
    def __hash__(self): return self.v * 7 + 1
    def __eq__(self, o): return isinstance(o, Key) and self.v == o.v
d = {Key(1): "one", Key(2): "two"}
s = {Key(1), Key(1), Key(2)}
print(d[Key(1)], d[Key(2)], len(s), Key(2) in s)

class Unhashable:
    def __eq__(self, o): return True
try:
    _ = {Unhashable(): 1}
except TypeError:
    print("unhashable_ok")

# 4. Parent class mutation propagates flags to existing subclasses
class P: pass
class Q(P): pass
q = Q()
P.__getattr__ = lambda self, nm: "from_P:" + nm
print(q.hello)

# 5. with + return when __exit__ raises must call __exit__ ONCE!
wlog = []
class BoomCM:
    def __enter__(self): return self
    def __exit__(self, *a):
        wlog.append("exit")
        raise RuntimeError("boom")
def wf():
    with BoomCM():
        return 42
try:
    wf()
except RuntimeError:
    wlog.append("caught")
print(wlog)

# 6. @staticmethod __enter__ / __exit__ descriptor binding
class StaticCM:
    @staticmethod
    def __enter__(): return "static_ok"
    @staticmethod
    def __exit__(*a): return False
with StaticCM() as sv:
    print(sv)

# 7. 0-arg super() immune to other captured class variables
class Other:
    def f(self): return "WRONG"
class Base:
    def f(self): return "Base_OK"
def make_sub(T):
    class Sub(Base):
        def f(self):
            def inner(): return T
            return super().f()
    return Sub
print(make_sub(Other)().f())

# 8. Custom exception __init__ + attrs + type(builtin_exc) + __suppress_context__
class MyExc(Exception):
    def __init__(self, a, b):
        self.a = a
        self.b = b
try:
    raise MyExc(10, 20) from ValueError("cause")
except MyExc as e:
    print(e.a, e.b, e.__suppress_context__, type(e).__name__)
try:
    1 / 0
except ZeroDivisionError as e:
    print(type(e).__name__, e.__suppress_context__)

# 9. object.__getattribute__ / __setattr__ delegation
class Deleg:
    def __getattribute__(self, nm):
        return object.__getattribute__(self, nm)
    def __setattr__(self, nm, v):
        object.__setattr__(self, nm, v * 3)
dg = Deleg()
dg.x = 7
print(dg.x)

# 10. Rich comparison non-bool return + __ne__ + __iadd__ + slice attrs
class RichA:
    def __lt__(self, o): return NotImplemented
    def __ne__(self, o): return "custom_ne"
class RichB:
    def __gt__(self, o): return "B_gt"
print(RichA() < RichB(), RichA() != RichB())

class Acc:
    def __init__(self, v): self.v = v
    def __iadd__(self, o): self.v += o; return self
ac = Acc(10)
ac += 5
print(ac.v)

class SliceBox:
    def __getitem__(self, k): return (k.start, k.stop, k.step)
print(SliceBox()[1:5:2])

# 11. match/case range + TypeError on invalid class / missing __match_args__
match range(2):
    case [r0, r1]:
        print("range_match", r0, r1)
class NoMA:
    def __init__(self, x): self.x = x
try:
    match NoMA(1):
        case NoMA(v): pass
except TypeError:
    print("no_match_args_ok")
X = 123
try:
    match 1:
        case X(): pass
except TypeError:
    print("bad_match_cls_ok")

# 12. Class-body comprehension scope isolation
try:
    class ScopedCls:
        x = 5
        y = [x for _ in range(2)]
except NameError:
    print("cls_comp_isolated_ok")
"""),

    ("generators_yield_from_async", r"""
# 1. Basic generator + lazy iteration + iter(g) is g
def count_up(n):
    i = 0
    while i < n:
        yield i
        i += 1

g = count_up(4)
print(iter(g) is g, list(g), list(g))

# 2. Bidirectional send() + return value via StopIteration.value
def accumulator(start):
    total = start
    while True:
        x = yield total
        if x is None:
            return total * 10
        total += x

acc = accumulator(5)
print(next(acc), acc.send(3), acc.send(7))
try:
    acc.send(None)
except StopIteration as e:
    print("ret_val:", e.value)

# 3. PEP 380 yield from delegation (send + return value + non-gen iterables)
def subgen(tag):
    a = yield (tag, 1)
    b = yield (tag, a)
    return a + b

def delegator():
    yield from [10, 20]
    r = yield from subgen("sub")
    yield ("got", r)

d = delegator()
print(next(d), next(d), next(d), d.send(100), d.send(23))
print(list(d))

# 4. throw() and close() with try/except/finally inside generator & yield from
log = []
def catch_gen():
    try:
        try:
            yield 1
            yield 2
        except ValueError as e:
            log.append(("caught", str(e)))
            yield 99
    finally:
        log.append("finally_done")

cg = catch_gen()
print(next(cg), cg.throw(ValueError, "boom"))
cg.close()
print("log:", log)

# 5. Generator expressions (eager outer iterable, lazy inner, single-arg call, closures)
def make_gen(scale):
    return (x * scale for x in range(1, 6) if x % 2 == 1)
print(list(make_gen(10)))
print(sum(x * x for x in range(1, 6)))
pairs = [(i, j) for i, j in ((a, b) for a in range(3) for b in range(a + 1))]
print(pairs)

# 6. async def & await + custom __await__
class Ready:
    def __init__(self, v):
        self.v = v
    def __await__(self):
        yield ("wait", self.v)
        return self.v * 2

async def inner_coro(x):
    r = await Ready(x)
    return r + 1

async def outer_coro():
    a = await inner_coro(10)
    b = await inner_coro(20)
    return a + b

def drive_coro(c):
    steps = []
    try:
        while True:
            steps.append(c.send(None))
    except StopIteration as e:
        return steps, e.value

print(drive_coro(outer_coro()))
"""),

    ("stdlib_native_and_frozen", r"""
# 1. sys & gc
import sys, gc
print("sys" in sys.modules, sys.version_info[0], sys.getrecursionlimit() >= 64)
print(gc.isenabled(), gc.collect() >= 0)

# 2. math
import math
from math import pi, sqrt, gcd, lcm, factorial, comb, perm, isqrt
print(round(math.sin(pi / 6), 6), round(math.cos(pi / 3), 6), round(math.atan2(1, 1), 6))
print(math.floor(-2.3), math.ceil(-2.3), math.trunc(-2.7), math.isclose(0.1 + 0.2, 0.3))
print(gcd(48, 18, 30), lcm(4, 6, 15), factorial(10), comb(10, 3), perm(5, 3), isqrt(1000))
print(math.isnan(math.nan), math.isinf(math.inf), math.isfinite(42.5), math.prod([2, 3, 4, 5]))

# 3. json round-trip
import json
data = {"name": "chai", "nums": [1, -42, 3.5, True, False, None], "nested": {"ok": "hi\n\"world\""}}
s = json.dumps(data)
back = json.loads(s)
print(back == data, json.loads('{"u": "\\u0041\\u00e9"}'))

# 4. hashlib (FIPS 180-4 SHA-256 / SHA-384 / SHA-512)
import hashlib
h = hashlib.sha256(b"hello")
h.update(b" world")
print(h.hexdigest())
print(hashlib.sha384(b"chai").hexdigest()[:16], hashlib.sha512(b"chai").hexdigest()[:16])

# 5. struct pack / unpack / calcsize
import struct
raw = struct.pack(">HId?4s", 0x1234, 0xDEADBEEF, 3.25, True, b"ab")
print(struct.calcsize(">HId?4s"), len(raw), struct.unpack(">HId?4s", raw))

# 6. random (deterministic with seed + invariants)
import random
random.seed(12345)
r1 = [random.randint(1, 100) for _ in range(5)]
random.seed(12345)
r2 = [random.randint(1, 100) for _ in range(5)]
xs = [1, 2, 3, 4, 5]
random.shuffle(xs)
print(r1 == r2, sorted(xs) == [1, 2, 3, 4, 5], len(random.sample(range(20), 5)))

# 7. itertools
import itertools as it
print(list(it.islice(it.count(10, 3), 5)))
print(list(it.chain([1, 2], (3, 4), range(5, 7))))
print(list(it.accumulate([1, 2, 3, 4])))
print(list(it.combinations([1, 2, 3, 4], 2)))
print(list(it.permutations([1, 2, 3], 2)))
print(list(it.pairwise([10, 20, 30, 40])))
print(list(it.zip_longest([1, 2], ["a", "b", "c"], fillvalue=0)))

# 8. functools + operator
import functools, operator
print(functools.reduce(operator.mul, [1, 2, 3, 4, 5]))
add10 = functools.partial(operator.add, 10)
print(add10(32))
@functools.lru_cache(maxsize=32)
def fib(n):
    return n if n < 2 else fib(n - 1) + fib(n - 2)
print(fib(20))

# 9. collections + heapq + bisect
from collections import deque, defaultdict, Counter, namedtuple
import heapq, bisect
dq = deque([1, 2, 3], maxlen=3)
dq.append(4)
dq.rotate(1)
print(list(dq))
dd = defaultdict(list)
dd["a"].append(1); dd["a"].append(2)
print(dd["a"])
c = Counter("abracadabra")
print(c.most_common(2), c.total())
Pt = namedtuple("Pt", "x y")
p = Pt(3, 4)
print(p.x, p.y, repr(p))
h = [5, 1, 8, 3, 2]
heapq.heapify(h)
print([heapq.heappop(h) for _ in range(len(h))])
arr = [10, 20, 30, 40]
print(bisect.bisect_left(arr, 25), bisect.bisect_right(arr, 30))

# 10. base64, copy, io, contextlib, statistics, fractions, os.path
import base64, copy, io, contextlib, statistics, fractions, os.path
enc = base64.b64encode(b"Chai Python 3!")
print(enc, base64.b64decode(enc))
orig = [[1, 2], {"a": [3]}]
dc = copy.deepcopy(orig)
dc[0].append(99)
print(orig[0], dc[0])
sio = io.StringIO()
sio.write("line1\nline2\n")
sio.seek(0)
print(sio.readline(), sio.read())
clog = []
@contextlib.contextmanager
def tag(nm):
    clog.append("enter:" + nm)
    try: yield nm.upper()
    finally: clog.append("exit:" + nm)
with tag("db") as v:
    clog.append("use:" + v)
with contextlib.suppress(ZeroDivisionError):
    _ = 1 / 0
print(clog)
print(statistics.mean([2, 4, 4, 4, 5, 5, 7, 9]), statistics.median([1, 3, 5, 7]))
f1 = fractions.Fraction(1, 3) + fractions.Fraction(1, 6)
print(str(f1), repr(f1))
print(os.path.join("/usr", "local", "bin"), os.path.dirname("/a/b/c.py"), os.path.splitext("/a/b.tar.gz"))

# 11. re
import re
m = re.search(r"(\w+)=(\d+)", "foo=123 bar=456")
print(m.group(0), m.group(1), m.group(2), m.span())
print(re.findall(r"\d+", "a1 b22 c333"))
print(re.sub(r"\d+", "#", "x1y22z333"))
print(re.split(r"[,;]\s*", "a, b;  c,d"))

# 12. asyncio
import asyncio
async def worker(nm, x):
    await asyncio.sleep(0)
    return f"{nm}:{x * 2}"
async def main():
    return await asyncio.gather(worker("a", 5), worker("b", 7), worker("c", 9))
print(asyncio.run(main()))
"""),

    ("pep442_del_weakref_time", r"""
import gc, weakref, time

# 1. PEP 442 __del__ finalizer runs at most once even on resurrection!
del_log = []
resurrected = []
class Resource:
    def __init__(self, name):
        self.name = name
    def __del__(self):
        del_log.append(self.name)
        if self.name == "phoenix":
            resurrected.append(self)

def make_and_drop():
    r1 = Resource("alpha")
    r2 = Resource("phoenix")
    return None

make_and_drop()
gc.collect()
print("del_log:", sorted(del_log), len(resurrected))
resurrected.clear()
gc.collect()
# PEP 442: phoenix must NOT be finalized a second time!
print("del_log_after_drop:", sorted(del_log))

# 2. weakref.ref + dead callback + WeakValueDictionary
cb_log = []
class Box:
    def __init__(self, v): self.v = v

wvd = weakref.WeakValueDictionary()
def test_weak():
    b = Box(77)
    r = weakref.ref(b, lambda ref: cb_log.append(ref() is None))
    wvd["k"] = b
    print("alive:", r().v, wvd["k"].v, "k" in wvd)
    return r

wr = test_weak()
gc.collect()
print("dead:", wr() is None, cb_log, "k" in wvd)

# 3. Real OS clocks via time module
t0 = time.monotonic()
t1 = time.monotonic()
print(t0 > 0, t1 >= t0, time.time() > 1700000000)
"""),

    ("m3_audit_regressions", r"""
import math, collections, itertools, functools, re, weakref

# 1. Nested try/except with yield inside inner except preserves outer active exception
def g_nested_exc():
    try:
        1 / 0
    except ZeroDivisionError:
        try:
            int("bad")
        except ValueError:
            yield 1
        raise
it = g_nested_exc()
print("nested_yield:", next(it))
try:
    next(it)
except ZeroDivisionError:
    print("nested_reraise_ok")

# 2. yield from forwards send() to custom sub-iterator
class SubIter:
    def __iter__(self): return self
    def __next__(self): return 10
    def send(self, v): return ("sent", v)
def outer_yf():
    yield from SubIter()
g2 = outer_yf()
print(next(g2), g2.send(42))

# 3. PEP 479: raising StopIteration inside generator becomes RuntimeError
def g_pep479():
    yield 1
    raise StopIteration("hi")
g3 = g_pep479()
print(next(g3))
try:
    next(g3)
except RuntimeError:
    print("pep479_ok")

# 4. Coroutines are not iterable / iterators
async def coro_f(): return 1
c = coro_f()
try:
    next(c)
except TypeError:
    print("coro_not_iter_ok")

# 5. weakref.ref equality & hash match target identity
class Obj: pass
o = Obj()
r1, r2 = weakref.ref(o), weakref.ref(o)
print("weakref_eq:", r1 == r2, hash(r1) == hash(r2))

# 6. math.lcm arbitrary precision (BigInt)
print("lcm_big:", math.lcm(2**30, 2**30 + 1))

# 7. collections.deque(maxlen=0)
dq0 = collections.deque([1, 2, 3], maxlen=0)
dq0.append(9)
print("deque0:", list(dq0))

# 8. itertools.islice(step=0) & combinations(r=-1) raise ValueError
try:
    list(itertools.islice([1, 2, 3], 0, 3, 0))
except ValueError:
    print("islice_valerr_ok")
try:
    list(itertools.combinations([1, 2], -1))
except ValueError:
    print("comb_valerr_ok")

# 9. functools.lru_cache supports keyword arguments
@functools.lru_cache(maxsize=8)
def kwf(x, y=1): return x * 10 + y
print("lru_kw:", kwf(2, y=3), kwf(2, y=3), kwf(2, y=5))

# 10. re.sub backreferences & re.split capturing groups
print("re_sub:", re.sub(r"(\w+)", r"\1!", "hi there"))
print("re_split:", re.split(r"(,)", "a,b,c"))
"""),

    ("jit_edge_cases_and_stress", r"""
# 1. OSR mid-loop + break + i48 overflow -> BigInt promotion inside hot JITted loop
acc = 1
for i in range(1, 65):
    acc = acc * 2
print("jit_bigint_pow:", acc)

# 2. Hot i48 & f64 math, floor/mod with negative operands, NaN canonicalization
def hot_math(n):
    s = 0
    f = 0.0
    for i in range(1, n + 1):
        s += (i * 3 - 1) // 2 + (i % 7)
        f += 1.5 * i - 0.5
    return s, f, (-7 // 2), (-7 % 2)
for _ in range(20):
    res_m = hot_math(100)
print("hot_math:", res_m)

# 3. f64 NaN comparisons inside JITted function
def nan_cmp(x, y):
    return (x < y, x <= y, x > y, x >= y, x == y, x != y)
nan = float("nan")
for _ in range(20):
    nc = nan_cmp(nan, 1.0)
    nc2 = nan_cmp(nan, nan)
print("nan_cmp:", nc, nc2)

# 4. Global mutation invalidates cached global slot inside JITted function!
GVAL = 10
def read_g(n):
    s = 0
    for i in range(n):
        s += GVAL
    return s
for _ in range(20):
    v1 = read_g(5)
GVAL = 100
v2 = read_g(5)
del GVAL
try:
    read_g(5)
    v3 = "BAD"
except NameError:
    v3 = "NAME_ERR_OK"
print("global_cache:", v1, v2, v3)

# 5. Direct native self-recursion + RecursionError guard + recovery
def rec_sum(n):
    if n <= 0:
        return 0
    return n + rec_sum(n - 1)
print("rec_sum:", rec_sum(50))

def inf_rec(n):
    return inf_rec(n + 1)
try:
    inf_rec(0)
    r_ok = "BAD"
except RecursionError:
    r_ok = "REC_ERR_OK"
print("inf_rec:", r_ok)

# 6. Exception thrown from helper inside JITted function unwinds cleanly
def div_loop(items):
    tot = 0
    for x in items:
        tot += 100 // x
    return tot
for _ in range(20):
    dv = div_loop([1, 2, 4, 5])
try:
    div_loop([1, 2, 0, 5])
    z_ok = "BAD"
except ZeroDivisionError:
    z_ok = "ZERO_DIV_OK"
print("jit_exc:", dv, z_ok)

# 7. Closures (OP_LOAD_DEREF / OP_STORE_DEREF) in hot JITted function
def make_acc(init):
    total = init
    def step(x):
        nonlocal total
        total += x
        return total
    return step
a = make_acc(10)
for i in range(1, 51):
    last_a = a(i)
print("jit_closure:", last_a)

# 8. In-place dunder (__iadd__) & __delitem__ inside JITted functions
class InplaceBox:
    def __init__(self, v): self.v = v
    def __add__(self, o): return InplaceBox(self.v + o)
    def __iadd__(self, o): self.v += o * 10; return self
def jit_iadd(c):
    c += 2
    return c.v
for _ in range(25):
    ri = jit_iadd(InplaceBox(1))

class DelMap:
    def __init__(self): self.d = {1: 2, 3: 4}
    def __delitem__(self, k): del self.d[k]
def jit_delitem(m):
    del m[1]
    return m.d
for _ in range(25):
    rd = jit_delitem(DelMap())
print("jit_dunders:", ri, rd)
"""),

    ("stdlib_m5_gamut_io_env", r"""
import sys, os, io, csv, textwrap, fnmatch, argparse, datetime, unittest, pathlib
from dataclasses import dataclass, field, asdict, astuple, replace
from typing import List, Dict, Optional, Any
from abc import ABC, abstractmethod

# 1. dataclasses + typing + abc
@dataclass
class Config:
    host: str = "localhost"
    port: int = 8080
    tags: list = field(default_factory=list)

c1 = Config("example.com", 443)
c1.tags.append("prod")
c2 = replace(c1, port=8443)
print("dc:", c1, asdict(c1), astuple(c2), c1 == c2, c1 == Config("example.com", 443, ["prod"]))

class Shape(ABC):
    @abstractmethod
    def area(self): pass
print("typing:", List[int] is not None, Optional[str] is not None, hasattr(Shape.area, "__isabstractmethod__"))

# 2. pathlib + real open() file I/O (text & binary)
p = pathlib.Path("/tmp/opencode/chai_m5_io_test.txt")
p.write_text("alpha\nbeta\ngamma\n")
print("pathlib:", p.name, p.stem, p.suffix, p.with_suffix(".md").name)
with open(str(p), "r") as f:
    lines = [ln.strip() for ln in f]
with open(str(p), "a") as f:
    f.write("delta\n")
print("open_io:", lines, p.read_text().strip().split("\n"))
pb = pathlib.Path("/tmp/opencode/chai_m5_io_test.bin")
pb.write_bytes(b"\x00\x01\xfe\xff")
print("bin_io:", pb.read_bytes())

# 3. csv
sio = io.StringIO()
w = csv.writer(sio)
w.writerow(["name", "note"])
w.writerow(["chai", 'fast, "lean"'])
sio.seek(0)
print("csv:", list(csv.reader(sio)))
sio.seek(0)
print("csv_dict:", list(csv.DictReader(sio)))

# 4. textwrap + fnmatch
print("dedent:", repr(textwrap.dedent("    a\n      b\n    c")))
print("wrap:", textwrap.wrap("one two three four five", width=10))
print("fnmatch:", fnmatch.filter(["a.py", "b.c", "test_1.py", "readme.md"], "*.py"))

# 5. argparse
ap = argparse.ArgumentParser()
ap.add_argument("--count", type=int, default=1)
ap.add_argument("-v", "--verbose", action="store_true")
ap.add_argument("target")
ns = ap.parse_args(["--count=5", "-v", "hello.py"])
print("argparse:", ns.count, ns.verbose, ns.target)

# 6. datetime
d1 = datetime.date(2024, 2, 28)
d2 = d1 + datetime.timedelta(days=2)
print("datetime:", str(d1), str(d2), (d2 - d1).days, str(datetime.datetime(2026, 12, 16, 9, 5, 3)))

# 7. unittest
class MathTest(unittest.TestCase):
    def run_all(self):
        self.assertEqual(2 + 2, 4)
        self.assertAlmostEqual(0.1 + 0.2, 0.3)
        with self.assertRaises(ZeroDivisionError):
            _ = 1 / 0
MathTest().run_all()
print("unittest_ok:", isinstance(sys.argv, list), "PATH" in os.environ, os.getenv("PATH") is not None)
"""),

    ("m6_builtin_types_metaclasses_hooks", r"""
# 1. Real PyType singletons for all builtins + bool subclasses int + type(int) is type
print(type(1) is int, isinstance(1, type(1)), isinstance([], type([])), type(int) is type)
print(issubclass(bool, int), isinstance(True, int), type(None) is type(None))
print(dict.fromkeys(["a", "b"], 0), bytes.fromhex("63686169"))

# 2. Subclassing builtin types (int, dict, list, str)
class MyInt(int):
    def double(self): return self * 2
mi = MyInt(5)
print(isinstance(mi, int), isinstance(mi, MyInt), mi + 1, mi == 5, mi < 10, mi.double())

class MyDict(dict):
    def total(self): return sum(self.values())
md = MyDict(a=10, b=20)
md["c"] = 30
print(isinstance(md, dict), md["a"], len(md), md.total(), sorted(md.keys()))

class MyList(list):
    def push2(self, x): self.append(x); self.append(x)
ml = MyList([1, 2])
ml.push2(3)
print(isinstance(ml, list), len(ml), list(ml))

# 3. Custom metaclass + type.__new__ + object.__new__
class Meta(type):
    def __new__(mcls, name, bases, ns):
        ns["tagged_by_meta"] = name.upper()
        return super().__new__(mcls, name, bases, ns)
    def meta_hello(cls):
        return "meta:" + cls.__name__

class Widget(metaclass=Meta):
    pass
class SubWidget(Widget):
    pass
print(Widget.tagged_by_meta, SubWidget.tagged_by_meta, type(Widget) is Meta, SubWidget.meta_hello())

class CustomNew:
    def __new__(cls, x):
        obj = object.__new__(cls)
        obj.val = x * 3
        return obj
print(CustomNew(7).val)

# 4. PEP 487 __init_subclass__ + __set_name__ + __class_getitem__
sub_log = []
class Base:
    def __init_subclass__(cls, **kw):
        sub_log.append((cls.__name__, kw))
class Child(Base, role="worker", level=2):
    pass
print("init_sub:", sub_log)

class NamedField:
    def __set_name__(self, owner, name):
        self.owner_name = owner.__name__
        self.attr_name = name
class Model:
    title = NamedField()
    count = NamedField()
print("set_name:", Model.__dict__["title"].owner_name, Model.__dict__["title"].attr_name, Model.__dict__["count"].attr_name)

class Box:
    @classmethod
    def __class_getitem__(cls, item):
        return (cls.__name__, item.__name__)
print("getitem:", Box[int], list[int] is not None, dict[str, int] is not None)
"""),

    ("m6_syntax_unpack_complex_async", r"""
import asyncio

# 1. Positional-only parameters `/` (PEP 570)
def f_pos(a, b, /, c, *, d=10):
    return a + b + c + d
print("posonly:", f_pos(1, 2, 3), f_pos(1, 2, c=3, d=20))
try:
    f_pos(a=1, b=2, c=3)
    print("BAD")
except TypeError:
    print("posonly_err_ok")

# 2. Starred unpacking in list/tuple/set/dict literals & starred assignment targets
xs = [2, 3]
print("star_lit:", [1, *xs, 4], (0, *xs, 5), sorted({1, *xs, 3, 4}))
d1 = {"a": 1, "b": 2}
d2 = {"b": 20, "c": 3}
print("dstar_dict:", {**d1, **d2, "d": 4}, {"x": 0, **d1})
first, *mid, last = [10, 20, 30, 40, 50]
*head, tail = (1, 2, 3)
print("star_assign:", first, mid, last, head, tail)

# 3. Matrix multiply `@` and `@=`
class Mat:
    def __init__(self, v): self.v = v
    def __matmul__(self, o): return Mat(self.v * o.v)
    def __imatmul__(self, o): self.v *= o.v + 1; return self
m = Mat(3) @ Mat(4)
m @= Mat(2)
print("matmul:", m.v)

# 4. Complex numbers (literals, arithmetic, abs, real/imag/conjugate)
z1 = 1 + 2j
z2 = 3 + 4j
print("complex:", z1 + z2, z1 * z2, z2 - z1, abs(z2), z1.real, z1.imag, z1.conjugate(), complex(5, 0) == 5)

# 5. async for & async with
class AsyncRange:
    def __init__(self, n): self.i = 0; self.n = n
    def __aiter__(self): return self
    async def __anext__(self):
        if self.i >= self.n: raise StopAsyncIteration
        v = self.i; self.i += 1
        await asyncio.sleep(0)
        return v

alog = []
class AsyncCM:
    async def __aenter__(self):
        await asyncio.sleep(0)
        alog.append("aenter")
        return "res"
    async def __aexit__(self, et, ev, tb):
        await asyncio.sleep(0)
        alog.append("aexit")
        return False

async def run_async():
    out = []
    async with AsyncCM() as v:
        out.append(v)
        async for x in AsyncRange(4):
            out.append(x)
    return out
print("async_for_with:", asyncio.run(run_async()), alog)

# 6. PEP 695 soft keyword `type Alias = ...`
type Point = tuple[int, int]
print("pep695:", Point is not None)
"""),

    ("m6_exec_eval_memview_types_str", r"""
import types, inspect, posixpath, warnings, re

# 1. exec / eval / compile / globals / locals
ns = {"base": 10}
exec("def add_base(x): return x + base\nval = add_base(32)", ns)
print("exec_eval:", ns["val"], eval("val * 2 + base", ns))
co = compile("base * 5 + 3", "<expr>", "eval")
print("compile_eval:", eval(co, ns))

g_var = 99
def check_scopes(p):
    q = p + 1
    loc = locals()
    return sorted(loc.keys()), loc["p"], loc["q"], "g_var" in globals()
print("scopes:", check_scopes(7))

# 2. memoryview
mv = memoryview(b"abcdef")
sub = mv[1:4]
print("memview:", len(mv), mv[0], mv[-1], sub.tobytes(), sub.tolist(), bytes(sub), sub.nbytes)

# 3. types, inspect, posixpath, warnings
sn = types.SimpleNamespace(a=1, b="two")
mp = types.MappingProxyType({"k": 42})
print("types:", repr(sn), mp["k"], inspect.isfunction(check_scopes), inspect.isclass(types.SimpleNamespace))
print("posixpath:", posixpath.normpath("/a/b/../c/./d"))

# 4. Extended str methods + str.maketrans / str.translate
print("splitlines:", "a\nb\r\nc\n".splitlines(), "a\nb\n".splitlines(True))
print("part:", "a:b:c".partition(":"), "a:b:c".rpartition(":"))
print("case:", "hELLo world".capitalize(), "hello world".title(), "AbC".swapcase())
print("pad:", "-42".zfill(5), "hi".ljust(5, "."), "hi".rjust(5, "."), "hi".center(6, "*"))
print("pred:", " \t\n".isspace(), "abc123".isalnum(), "abc".islower(), "ABC".isupper())
print("rem:", "pre_val".removeprefix("pre_"), "val.py".removesuffix(".py"))
tbl = str.maketrans("aeiou", "12345", "x")
print("trans:", "hexallo".translate(tbl), "a\tb".expandtabs(4))
print("re_flags:", int(re.ASCII), int(re.VERBOSE), re.escape("a.b+c"))
"""),

    ("m7_compress_zip_unicode", r"""
import zlib, gzip, bz2, zipfile, io, hashlib, unicodedata

payload = b"Hello Chai Python 3.12! " * 64 + bytes(range(256))

# 1. zlib (RFC 1950 + raw deflate + crc32 + adler32)
zc = zlib.compress(payload)
print("zlib:", zlib.decompress(zc) == payload, len(zc) < len(payload), zlib.crc32(payload), zlib.adler32(payload))
zraw = zlib.compress(payload, -1, -15)
print("zlib_raw:", zlib.decompress(zraw, -15) == payload)

# 2. gzip (RFC 1952)
gc = gzip.compress(payload)
print("gzip:", gzip.decompress(gc) == payload, gc[:2] == b"\x1f\x8b")

# 3. bz2 (BWT + MTF + Huffman)
bc = bz2.compress(payload)
print("bz2:", bz2.decompress(bc) == payload, bc[:3] == b"BZh")

# 4. zipfile (ZIP_STORED + ZIP_DEFLATED in-memory BytesIO roundtrip)
buf = io.BytesIO()
with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as zf:
    zf.writestr("hello.txt", "Hello from Chai ZipFile!\n" * 10)
    zf.writestr("raw.bin", bytes(range(64)), zipfile.ZIP_STORED)
raw_zip = buf.getvalue()
with zipfile.ZipFile(io.BytesIO(raw_zip), "r") as zf:
    print("zip:", zf.namelist(), zf.read("hello.txt")[:24], len(zf.read("raw.bin")), zf.read("raw.bin")[63])

# 5. hashlib.blake2b + unicodedata
print("blake2b:", hashlib.blake2b(b"chai").hexdigest()[:32])
print("unicode:", unicodedata.category("A"), unicodedata.category("a"), unicodedata.category("5"), unicodedata.category(" "))
"""),

    ("m7_os_proc_socket_venv", r"""
import os, sys, shutil, tempfile, secrets, subprocess, socket, pathlib, venv, importlib.metadata

# 1. Real OS filesystem + pathlib + shutil + tempfile
with tempfile.TemporaryDirectory(prefix="chai_m7_") as td:
    p = pathlib.Path(td)
    sub = p / "sub" / "nested"
    sub.mkdir(parents=True, exist_ok=True)
    f1 = sub / "hello.txt"
    f1.write_text("hello chai fs")
    f2 = sub / "copy.txt"
    shutil.copyfile(str(f1), str(f2))
    os.rename(str(f2), str(sub / "renamed.txt"))
    print("fs:", p.is_dir(), f1.is_file(), os.path.getsize(str(f1)), sorted(os.listdir(str(sub))))
    walked = [(len(ds), sorted(fs)) for r, ds, fs in os.walk(td)]
    print("walk_cnt:", len(walked), walked[-1][1])

# 2. CSPRNG os.urandom & secrets
r1 = os.urandom(32)
r2 = os.urandom(32)
print("secrets:", len(r1), r1 != r2, len(secrets.token_hex(16)), secrets.compare_digest("abc", "abc"), secrets.compare_digest("abc", "abd"))

# 3. Real subprocess.run with stdout, stderr, stdin piping & returncode
cp = subprocess.run(["/bin/sh", "-c", "read line; echo out:$line; echo err_msg >&2"], input="chai_pipe\n", capture_output=True, text=True)
print("subproc:", cp.returncode, cp.stdout.strip(), cp.stderr.strip(), shutil.which("sh") is not None)

# 4. Real loopback TCP socket server + client
srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
srv.bind(("127.0.0.1", 0))
srv.listen(4)
port = srv.getsockname()[1]
cli = socket.create_connection(("127.0.0.1", port))
cli.sendall(b"ping_chai")
conn, _ = srv.accept()
got = conn.recv(64)
conn.sendall(b"pong:" + got)
reply = cli.recv(64)
conn.close(); cli.close(); srv.close()
print("socket:", socket.gethostbyname("localhost"), port > 0, got, reply)

# 5. PEP 405 venv.create + importlib.metadata
with tempfile.TemporaryDirectory(prefix="chai_venv_") as vd:
    venv.create(vd, with_pip=False)
    has_cfg = os.path.isfile(os.path.join(vd, "pyvenv.cfg"))
    has_act = os.path.isfile(os.path.join(vd, "bin", "activate"))
    sp = os.path.join(vd, "lib", "python3.12", "site-packages")
    os.makedirs(os.path.join(sp, "demo-1.2.3.dist-info"), exist_ok=True)
    with open(os.path.join(sp, "demo-1.2.3.dist-info", "METADATA"), "w") as mf:
        mf.write("Metadata-Version: 2.1\nName: demo\nVersion: 1.2.3\n")
    sys.path.insert(0, sp)
    ver = importlib.metadata.version("demo")
    sys.path.pop(0)
    print("venv_meta:", has_cfg, has_act, ver)
"""),

    ("m9_ecosystem_parity", r"""
import abc, collections, collections.abc, inspect, re, struct, typing, urllib.parse

# 1. Builtin subclassing with super().__new__ & super().__repr__ (MarkupSafe pattern)
class Markup(str):
    def __new__(cls, obj=""):
        return super().__new__(cls, obj)
    def __repr__(self):
        return f"Markup({super().__repr__()})"
m = Markup("a<b>c")
print("markup:", str(m), repr(m), m.rsplit("b", 1), "foo_1".isidentifier(), "1foo".isidentifier())

# 2. __iter__ returning generator + custom __next__ + del lst[slice] + list.remove (Jinja2 pattern)
class Stream:
    def __init__(self, xs): self._xs = list(xs); self._i = 0
    def __iter__(self):
        for x in self._xs: yield x * 10
    def __next__(self):
        if self._i >= len(self._xs): raise StopIteration
        v = self._xs[self._i]; self._i += 1; return v
st = Stream([1, 2, 3])
print("iter_gen:", list(st), next(st), next(st))
buf = [10, 20, 30, 40, 50]
del buf[1:3]
buf.remove(40)
print("del_slice:", buf)

# 3. Multi-arg set.union / difference / intersection
print("sets_multi:", sorted({1}.union([2], {3, 4})), sorted({1, 2, 3, 4}.difference([2], {4})))

# 4. exec(code, globs, locs) + code.co_filename
g = {"k": 5}; l = {}
exec("def fn(x): return x + k\nout = fn(7)", g, l)
print("exec_locs:", l["out"], "out" in g, l["fn"].__code__.co_name)

# 5. int.from_bytes / to_bytes / bit_length & bytes.maketrans / translate
print("int_bytes:", int.from_bytes(b"\x01\x02", byteorder="big"), (258).to_bytes(2, "big"), (255).bit_length())
btbl = bytes.maketrans(b"abc", b"XYZ")
print("btrans:", b"a1b2c3".translate(btbl, b"123"))

# 6. ABCMeta.register + typing.NamedTuple + re.VERBOSE named groups + urllib.parse + struct.Struct
print("abc_reg:", isinstance({}, collections.abc.Mapping), isinstance("hi", collections.abc.Hashable))
class Pt(typing.NamedTuple):
    x: int
    y: int = 10
pt = Pt(x=3)
print("namedtup:", pt.x, pt.y, pt[0], pt[1])
rx = re.compile(r'''
    (?P<maj>\d+)  # major
    \.
    (?P<min>\d+)  # minor
''', re.VERBOSE)
mm = rx.search("v3.12")
print("re_v:", mm.group("maj"), mm.group("min"), mm.groupdict())
print("url:", urllib.parse.quote("a b/c"), urllib.parse.unquote("a%20b/c"), struct.Struct("<HH").unpack(struct.Struct("<HH").pack(7, 9)))
"""),

    ("jit_ic_fstr_pow_edge", r"""
# 1. Builtins IC soundness: shadow, delete, mutate, exec, alias
def hot_len_ord(xs):
    t = 0
    for x in xs:
        t += len(x) + ord(x[0])
    return t

xs = ["abc", "def", "ghi"] * 10
r1 = hot_len_ord(xs)
globals()["len"] = lambda s: 1000
globals()["ord"] = lambda c: 500
r2 = hot_len_ord(xs)
del globals()["len"]
del globals()["ord"]
r3 = hot_len_ord(xs)
print("IC1:", r1, r2, r3)

ns = {"len": lambda s: 42}
exec("def f(a):\n  t = 0\n  for i in range(40): t += len(a)\n  return t\nres = f([1,2,3])", ns)
print("IC2:", ns["res"])

def call1(fn, arg):
    s = 0
    for _ in range(30):
        s += fn(arg)
    return s
print("IC3:", call1(len, "hé🔥"), call1(ord, "é"), call1(ord, "🔥"), call1(lambda x: 99, "abc"))

class MyLen:
    def __len__(self): return 77
class MyList(list): pass
ml = MyList([1, 2, 3, 4])
def test_lens(objs):
    out = []
    for _ in range(25):
        out = [len(o) for o in objs]
    return out
print("IC4:", test_lens(["a🔥b", [1, 2], (1, 2, 3), {1, 2, 3, 4}, {"a": 1}, MyLen(), ml, range(1 << 46)]))

def test_ord_err(v):
    for _ in range(20):
        try:
            return ord(v)
        except Exception as e:
            return type(e).__name__
print("IC5:", test_ord_err(""), test_ord_err("ab"), test_ord_err(123))

# 2. Inline subscr & unpack edge cases (ASCII, UTF-8, negative, wrong unpack)
def test_subscr():
    s1 = "abcdef"
    s2 = "hé🔥z"
    t = (10, 20, 30)
    res = []
    for _ in range(25):
        res = [s1[0], s1[-1], s2[0], s2[1], s2[2], s2[-1], t[0], t[-1]]
    return res
print("SUB1:", test_subscr())

def test_unpack_errs():
    out = []
    for seq in [(1, 2), [3, 4], (1,), (1, 2, 3), "ab", (x for x in [5, 6])]:
        try:
            a, b = seq
            out.append((a, b))
        except ValueError:
            out.append("VE")
    return out
for _ in range(25):
    u_res = test_unpack_errs()
print("UNP1:", u_res)

# 3. Zero-alloc f-strings edge cases
class CustomStr:
    def __str__(self): return "CS"
    def __repr__(self): return "CR"
def test_fstr():
    cs = CustomStr()
    out = ""
    for i in range(25):
        out = f"{True}:{False}:{None}:{0}:{-1}:{-140737488355328}:{140737488355327}:{1<<70}:{cs}:{cs!r}:{i:03d}:hé🔥"
    return out
print("FSTR1:", test_fstr())

# 4. Constant slice folding edge cases
def test_slices():
    s = "abcdefghij"
    u = "αβγδεζ"
    out = []
    for _ in range(25):
        out = [s[1:-1], s[::-1], s[:0], s[::2], s[100:200], s[-100:-50], s[-(1<<46):], u[1:-1], u[::-1]]
    return out
print("SL1:", test_slices())

try:
    _ = "abc"[::0]
    print("SL_ZERO: FAIL")
except ValueError:
    print("SL_ZERO: VE")

# 5. Deep recursion + stack realloc inside OP_CALL_KW & JIT-to-JIT closures + generator closures
def make_c(x):
    def inner(y, *, k=1):
        if y <= 0: return x + k
        return inner(y - 1, k=k + 1)
    return inner
c_fn = make_c(10)
print("REC_KW:", c_fn(120, k=5))

def make_gen_c(n):
    def gen():
        for i in range(n):
            yield i * n
    return gen
gs = [list(make_gen_c(i)()) for i in range(1, 25)]
print("GEN_C:", sum(sum(g) for g in gs))

def boom(n):
    if n == 0: return 1 // 0
    return boom(n - 1) + 1
for _ in range(20):
    try:
        boom(5)
    except ZeroDivisionError:
        pass
print("EXC_JIT: OK")

# 6. Montgomery pow(a, e, m) across all modulus shapes (MSB=1, MSB=0, even, negative, 1)
mods = [
    (1 << 256) - 189,
    (1 << 384) - 317,
    (1 << 255) - 19,
    (1 << 64) + 1,
    (1 << 96) + 3,
    (1 << 130) + 5,
    (1 << 64) - 59,
    (1 << 128),
    1,
    -97,
]
pout = []
for m in mods:
    for a in [0, 1, 2, -5, (1 << 200) + 12345]:
        for e in [0, 1, 2, 17, 65537]:
            pout.append(pow(a, e, m))
print("POW:", sum(pout) & ((1 << 64) - 1))

# 7. Transitioning AttrIC + PyType dunder cache + OP_MATCH_POS_ATTR invalidation under dynamic patching
class DynBox:
    __match_args__ = ("x", "y")
    def __init__(self, x, y):
        self.x = x
        self.y = y

def mk_and_match(a, b):
    o = DynBox(a, b)
    match o:
        case DynBox(u, v):
            return (u, v, o.x)
    return None

# Warm up JIT transitioning SET_ATTR IC, GET_ATTR IC, PyType cache, and OP_MATCH_POS_ATTR IC
res_before = [mk_and_match(i, i + 10) for i in range(30)][-1]
# Dynamically replace __match_args__ and add a @property overriding `x` and a new __init__!
DynBox.__match_args__ = ("y", "x")
class _PropX:
    def __get__(self, obj, tp=None):
        return obj._hidden + 100
    def __set__(self, obj, val):
        obj._hidden = val * 2
DynBox.x = _PropX()
res_after_prop = mk_and_match(3, 7)
DynBox.__init__ = lambda self, x, y: (setattr(self, "x", x + 1), setattr(self, "y", y + 1)) and None
res_after_init = mk_and_match(3, 7)
print("DYN_IC:", res_before, res_after_prop, res_after_init)

# 8. Wave A3 compiler soundness: del-in-loop UnboundLocalError, walrus aliasing, atomic-dst exception safety
def test_del_loop():
    x = 10
    out = []
    for i in range(3):
        try:
            out.append(x)
        except UnboundLocalError:
            out.append("ULE")
        if i == 0:
            del x
    return out

def test_walrus_alias(x):
    return (x + (x := x + 5), x)

def test_exc_assign():
    x = 99
    try:
        x = [1, 2, 1 // 0]
    except ZeroDivisionError:
        pass
    try:
        x = 1 // 0
    except ZeroDivisionError:
        pass
    return x

def test_cond_unbound(flag):
    if flag:
        v = 7
    try:
        return v
    except UnboundLocalError:
        return -1

print("A3:", test_del_loop(), test_walrus_alias(10), test_exc_assign(), test_cond_unbound(False), test_cond_unbound(True))

# 9. Wave C1 OP_FOR_ITER_U2 & OP_LOAD_METHOD/OP_CALL_METHOD edge cases
class MethBox:
    def f(self, x): return x + 10
    @staticmethod
    def sm(x): return x + 20
    @classmethod
    def cm(cls, x): return cls.__name__ + ":" + str(x)

mb = MethBox()
m_order = []
def _mark():
    m_order.append("arg")
    return 1
try:
    mb.missing(_mark())
except AttributeError:
    m_order.append("AE")
r1 = (mb.f(5), mb.sm(5), mb.cm(5))
mb.f = lambda x: x * 100
r2 = mb.f(5)
# OP_FOR_ITER_U2: enumerate, dict.items, zip, list-of-pairs, wrong-length ValueError
u2_a = [(i, x) for i, x in enumerate(["a", "b"])]
u2_b = [(k, v) for k, v in {"x": 1, "y": 2}.items()]
u2_c = [(a, b) for a, b in zip([1, 2], [3, 4])]
u2_err = []
for bad in [[(1,)], [(1, 2, 3)]]:
    try:
        for a, b in bad:
            pass
    except ValueError:
        u2_err.append("VE")
print("C1:", m_order, r1, r2, u2_a, u2_b, u2_c, u2_err)

# 10. break/continue inside except & match inside loops (c.aux_jmps isolation + OP_POP_EXCEPT)
def test_brk_exc_match():
    s = "abc"
    pos = 0
    seen = []
    while True:
        try:
            seen.append(s[pos])
        except IndexError:
            break
        pos += 1
    out = []
    for x in [1, 2, 3, 4]:
        match x:
            case 3:
                break
            case v:
                out.append(v)
    c_out = []
    for x in [1, 0, 2]:
        try:
            c_out.append(10 // x)
        except ZeroDivisionError:
            continue
        c_out.append(-x)
    return (seen, out, c_out)
print("BRK_EXC:", test_brk_exc_match())

# 11. Closure capture inside annotated assignment (AST_ANN_ASSIGN) & match when enclosing fn has freevars
def test_ann_capture(outer):
    def mid(x):
        y = x + outer
        g: list = list(y + i for i in range(3))
        match x:
            case 10:
                f = lambda z: y + z
                return g, f(5)
        return g, 0
    return mid(10)
print("ANN_CAP:", test_ann_capture(100))

# 12. break/continue inside for..else & while..else must target enclosing loop!
def test_for_else_break():
    s = "ab"
    pos = 0
    seen = []
    while True:
        for c in "xyz":
            if pos < len(s) and s[pos] == c:
                pos += 1
                break
        else:
            try:
                seen.append(s[pos])
                pos += 1
            except IndexError:
                break
    return seen, list(reversed({"a": 1, "b": 2, "c": 3})), list(reversed("chai"))
print("FOR_ELSE_BRK:", test_for_else_break())

# 13. __set__-only descriptor (no __get__) reads from instance __dict__ + private name mangling
class _SetOnlyDesc:
    def __set__(self, obj, val): obj.__dict__["x"] = val * 10
class _SetOnlyHost:
    x = _SetOnlyDesc()
    def __init__(self, v): self.x = v; self.__priv = v + 1
    def get_priv(self): return self.__priv
_soh = _SetOnlyHost(4)
print("SETONLY_MANGLE:", _soh.x, _soh.get_priv(), _soh._SetOnlyHost__priv)
"""),

    ("perf_waves_p1_p6_invariants", r"""
import gc, re

# 1. Wave P1: vm.types_head weak GC unlinking + dynamic flag propagation
class P1Base: pass
class P1Sub(P1Base): pass
class P1Grand(P1Sub): pass
for i in range(120):
    T = type(f"Tmp{i}", (P1Base,), {"v": i})
    assert T().v == i
del T
gc.collect()
g = P1Grand()
P1Base.__getattr__ = lambda self, n: f"dyn:{n}"
r_dyn1 = g.hello
del P1Base.__getattr__
try:
    _ = g.hello
    r_dyn2 = "BAD"
except AttributeError:
    r_dyn2 = "AE"
print("P1:", r_dyn1, r_dyn2)

# 2. Wave P3: re_vm 128-bit first_mask, negative lookahead/lookbehind, endpos, UTF-8, IGNORECASE, lazy lastindex/lastgroup
re_cases = [
    (re.compile("a"), "", 0, None),
    (re.compile("a"), "a", 0, 0),
    (re.compile("a"), "a", 0, -1),
    (re.compile("a*"), "", 0, None),
    (re.compile("é+"), "ééx", 0, None),
    (re.compile("[a-z]+", re.I), "ABC", 0, None),
    (re.compile(r"(?!foo)bar"), "bar", 0, None),
    (re.compile(r"(?!foo)bar"), "foobar", 0, None),
    (re.compile(r"(?<=foo)\d+"), "barfoo42", 0, None),
    (re.compile(r"^abc", re.M), "x\nabc", 2, None),
    (re.compile(r"(?P<a>\d+)|(?P<b>[a-z]+)"), "xyz", 0, None),
]
re_out = []
for p, s, pos, ep in re_cases:
    m = p.match(s, pos) if ep is None else p.match(s, pos, ep)
    re_out.append(None if m is None else (m.span(), m.lastindex, m.lastgroup))
    ms = p.search(s, pos) if ep is None else p.search(s, pos, ep)
    re_out.append(None if ms is None else (ms.span(), ms.lastindex, ms.lastgroup))
print("P3:", re_out)

# 3. Wave P4: JIT with handler_len > 0 (try/except/finally/with, pc==0/pc==1, fast_callee, OSR, call_ex)
def j_pc0(d, k):
    try: return d[k]
    except KeyError: return -1
def j_pc1(x):
    y = x
    try: return 100 // y
    except ZeroDivisionError: return -99
def j_fast(x): return 10 // x
def j_caller(x, catch_it):
    if catch_it:
        try: return j_fast(x)
        except ZeroDivisionError: return -7
    return j_fast(x)
class JCtx:
    def __init__(self, sup=False): self.sup = sup; self.log = []
    def __enter__(self): self.log.append("en"); return self
    def __exit__(self, et, ev, tb): self.log.append("ex"); return self.sup
def j_with(flag, sup):
    c = JCtx(sup)
    with c:
        if flag: raise ValueError("x")
    return tuple(c.log)
def j_call_ex(a, kw):
    def h(*xs, **kws): return (sum(xs), kws["z"])
    return h(*[1, *a], **{**kw, "z": 9})

j_res = []
d = {"ok": 5}
for i in range(30):
    j_res.append(j_pc0(d, "ok" if i % 2 == 0 else "no"))
    j_res.append(j_pc1(4 if i % 3 else 0))
    j_res.append(j_caller(2 if i % 2 == 0 else 0, True))
    j_res.append(j_with(i % 2 == 1, True))
    j_res.append(j_call_ex([2, 3], {"k": 1}))
try:
    j_caller(0, False)
    j_esc = "BAD"
except ZeroDivisionError:
    j_esc = "ZDE"
print("P4:", j_res[-5:], j_esc)

# 4. Wave P5: BigInt stack Knuth-D, quotient-free mod, binary odd modinv + >2048-bit fallback + gcd>1
p256 = 0xffffffff00000001000000000000000000000000ffffffffffffffffffffffff
p3072 = (1 << 3072) - 1103717
q1, r1 = divmod(-p256 - 5, p256)
q2, r2 = divmod(p3072 * 123456789012345 + 77, p3072)
inv1 = pow(12345678901234567890123456789, -1, p256)
inv2 = pow(13, -1, 1 << 128)
inv3 = pow(9876543210987654321, -1, p3072)
try:
    pow(6, -1, 9)
    inv_err = "BAD"
except ValueError:
    inv_err = "VE"
print("P5:", q1, r1 == p256 - 5, q2, r2, (12345678901234567890123456789 * inv1) % p256, (13 * inv2) % (1 << 128), (9876543210987654321 * inv3) % p3072, inv_err)
"""),

    ("perf_waves_p7_p11_invariants", r"""
import gc, re

# 1. Wave P7: OP_LOAD_METHOD AttrIC + del-shadow + del M.f + mutated __defaults__
class P7C:
    def foo(self, x=10): return ("cls", x)
def p7_call(o, ud=False): return o.foo() if ud else o.foo(5)
a = P7C(); a.foo = lambda x=10: ("a", x); del a.foo
b = P7C(); b.foo = lambda x=10: ("b", x)
for _ in range(25): _ = p7_call(a)
r_p7 = [p7_call(a), p7_call(b), p7_call(a, True), p7_call(b, True)]
class P7M:
    def f(self, x=1, y=2): return x + y
def p7_m(o): return o.f() + o.f(10) + o.f(10, 20)
m = P7M()
for _ in range(25): r1 = p7_m(m)
P7M.f = lambda self, x=1, y=2: x * 100 + y
gc.collect()
r2 = p7_m(m)
del P7M.f; gc.collect()
try: p7_m(m); r3 = "BAD"
except AttributeError: r3 = "AE"
def p7_g(x, y=7): return x + y
for _ in range(25): _ = p7_g(3)
p7_g.__defaults__ = (10, 20, 30, 40)
print("P7:", r_p7, r1, r2, r3, p7_g(3), p7_g())

# 2. Wave P8: native re.Pattern.{match,fullmatch,search}, __self__, kwargs, unbound, str subclass
rx = re.compile(r"(?P<k>[a-z]+)=(\d+)")
class P8Str(str): pass
m1 = rx.match("abc=123")
m2 = rx.match(string="xxabc=123", pos=2, endpos=9)
m3 = re.Pattern.match(rx, "abc=123")
m4 = rx.search("xxabc=123yy", pos=1)
m5 = rx.match(P8Str("foo=99"))
print("P8:", rx.match.__self__ is rx, m1.groupdict(), m2.span(), m3.group(2), m4.span(), m5.group(0), type(m5.string) is P8Str)

# 3. Wave P10: 64-bit bi_mul_raw (odd/even/max-carry) + JIT TAG_STR/NaN/subclass ==/!=
nums = [(1 << b) - 1 for b in (31, 32, 33, 63, 64, 65, 95, 96, 97, 129, 255, 256, 257)]
acc = 0
for x in nums:
    for y in nums:
        acc ^= ((x * y) & 0xFFFFFFFFFFFFFFFF)
class NeverEq:
    def __eq__(self, o): return False
    def __ne__(self, o): return True
class P10Str(str):
    def __eq__(self, o): return "EQ"
    def __ne__(self, o): return "NE"
def hot_eq(u, v): return (u == v, u != v)
nan = float("nan"); ne = NeverEq(); ps = P10Str("a")
pairs = [("a", "a"), ("a", "b"), ("ab"[:1], "ac"[:1]), ("é", "é"), (nan, nan), (ne, ne), (ps, "a"), (1<<100, 1<<100), (1<<100, (1<<100)+1)]
for _ in range(25): cmp_res = [hot_eq(u, v) for u, v in pairs]
print("P10:", hex(acc), cmp_res)

# 4. Wave P11: yield from zero-alloc fast-stop (return val, None return, explicit StopIteration, send)
def sub_ret(n):
    acc = 0
    for i in range(n):
        got = yield i
        acc += (got or 0)
    return acc + 100
def sub_none():
    yield 1
    yield 2
class SubIter:
    def __init__(self): self.done = False
    def __iter__(self): return self
    def __next__(self):
        if not self.done: self.done = True; return 7
        raise StopIteration("explicit_val")
def outer():
    r1 = yield from sub_ret(3)
    r2 = yield from sub_none()
    r3 = yield from SubIter()
    yield (r1, r2, r3)

g = outer()
ys = [next(g)]
ys.append(g.send(10))
ys.append(g.send(20))
ys.append(g.send(30))
for x in g: ys.append(x)
print("P11:", ys)
"""),

    ("silicon_waves_s1_s5_invariants", r"""
import gc, heapq, io, base64, binascii, functools, re
from collections import deque

# 1. Wave S1: 36-attr PyInstance ext_slots (0->8->16->32), match, vars, __dict__, cross-module fast-JIT
class Huge:
    __match_args__ = ("a0", "a10", "a25", "a35")
    def __init__(self, base):
        self.a0 = base; self.a1 = base+1; self.a2 = base+2; self.a3 = base+3
        self.a4 = base+4; self.a5 = base+5; self.a6 = base+6; self.a7 = base+7
        self.a8 = base+8; self.a9 = base+9; self.a10 = base+10; self.a11 = base+11
        self.a12 = base+12; self.a13 = base+13; self.a14 = base+14; self.a15 = base+15
        self.a16 = base+16; self.a17 = base+17; self.a18 = base+18; self.a19 = base+19
        self.a20 = base+20; self.a21 = base+21; self.a22 = base+22; self.a23 = base+23
        self.a24 = base+24; self.a25 = base+25; self.a26 = base+26; self.a27 = base+27
        self.a28 = base+28; self.a29 = base+29; self.a30 = base+30; self.a31 = base+31
        self.a32 = base+32; self.a33 = base+33; self.a34 = base+34; self.a35 = base+35
    def read_mix(self): return self.a0 + self.a7 + self.a8 + self.a16 + self.a25 + self.a35
    def bump_mix(self, k): self.a0 += k; self.a8 += k; self.a20 += k; self.a35 += k

def m_huge(h):
    match h:
        case Huge(x, y, z, w): return (x, y, z, w)
hs = [Huge(i) for i in range(30)]
gc.collect()
for h in hs: h.bump_mix(10)
h0 = Huge(1)
d0 = vars(h0)
h1 = Huge(2); h1.__dict__ = {"z": 42}; gc.collect()
m1 = {"M1_VAL": 1000}
exec("def mk(x): return (globals()['M1_VAL'], (lambda y: M1_VAL + x + y)(5))\n", m1)
m2 = {"mk": m1["mk"], "M1_VAL": -999}
exec("def run_x():\n  r = None\n  for i in range(30): r = mk(i)\n  return r\n", m2)
print("S1:", hs[-1].read_mix(), m_huge(hs[-1]), len(d0), d0["a0"], d0["a35"], h1.z, m2["run_x"]())

# 2. Wave S3: native heapq, O(1) deque, StringIO/BytesIO, base64/binascii codec+crc32, true O(1) lru_cache
hq = []
for v in [(5, "e"), (1, "a"), (3, "c"), (1, "aa"), (2, "b")]: heapq.heappush(hq, v)
hp = [heapq.heappop(hq) for _ in range(len(hq))]
dq = deque([1, 2, 3, 4, 5], maxlen=3); dq.append(6); dq.appendleft(0)
sio = io.StringIO("hello world"); sio.write("HELLO"); sio.seek(6); sio.write("CHAI!"); sio.truncate(11)
bio = io.BytesIO(b"abcdef"); bio.seek(2); bio.write(b"XY"); bio.seek(8); bio.write(b"Z")
raw = b"\x00\x01Hello Chai!\xff"
b64 = base64.b64encode(raw)
c_hits = [0]
@functools.lru_cache(maxsize=3)
def sq(x): c_hits[0] += 1; return x * x
lru_v = [sq(1), sq(2), sq(3), sq(1), sq(4), sq(2), c_hits[0]]
print("S3:", hp, list(dq), sio.getvalue(), bio.getvalue(), base64.b64decode(b64) == raw, binascii.unhexlify(binascii.hexlify(raw)) == raw, binascii.crc32(raw), lru_v)

# 3. Wave S4: NEON/SSE2 simd_find_byte / simd_find_mem / simd_count_mem across lengths 0..500 + UTF-8 + re
s4_out = []
for n in (0, 1, 15, 16, 17, 32, 33, 200):
    s = "a" * n + "Z" + "a" * n
    s4_out.append(("Z" in s, "Q" in s, "aZa" in s, s.find("Z"), s.count("aa"), re.search("Z", s).start()))
u = "héllo🔥world🔥end"
print("S4:", s4_out[-3:], ("🔥" in u, u.find("🔥"), u.count("🔥"), u.replace("l", "L")))

# 4. Wave S5: generator fast-path over range/list/tuple
def g_mix(n):
    for i in range(n): yield i
    for x in [10, 20]: yield x
    for y in (30, 40): yield y
print("S5:", sum(sum(g_mix(20)) for _ in range(30)))
"""),

    ("steady_state_waves_ss1_ss5", r"""
import gc, heapq, weakref
from collections import deque

# 1. PEP 3135 lazy __class__ + super() + nested closure super() + default-arg fast JIT calls
class Base:
    def f(self, x, y=10, z=20): return x + y + z
    def g(self, x): return x * 2
class Child(Base):
    def f(self, x, y=10, z=20): return super().f(x, y, z) + 1
    def nested_sup(self, x):
        def inner(): return super(__class__, self).g(x)
        return inner()
    def fast_def(self, a, b=3, c=7): return a * 100 + b * 10 + c
ch = Child()
fd_acc = 0
for i in range(40):
    fd_acc += ch.fast_def(i) + ch.fast_def(i, 5) + ch.fast_def(i, 5, 9)
print("SS1:", ch.f(1), ch.f(1, 2), ch.nested_sup(21), fd_acc)

# 2. Native Generator JIT: yield, send, throw, try/except, yield from, inline saved_regs
def g_jit(n):
    acc = 0
    for i in range(n):
        try:
            got = yield acc + i
            if got is not None: acc += got
        except ValueError:
            acc += 100
    return acc
def g_wrap(n):
    r = yield from g_jit(n)
    yield r + 1000
outs = []
for _ in range(25):
    g = g_jit(4)
    v0 = next(g); v1 = g.send(10); v2 = g.throw(ValueError("boom")); v3 = next(g)
    try: next(g)
    except StopIteration as e: outs.append((v0, v1, v2, v3, e.value))
print("SS2:", outs[-1], list(g_wrap(3)))

# 3. Generational GC (old -> young write barriers across list, dict, set, instance, ext_slots, cell, deque, heapq, weakref)
class Box:
    def __init__(self):
        self.a0 = 0; self.a1 = 1; self.a2 = 2; self.a3 = 3
        self.a4 = 4; self.a5 = 5; self.a6 = 6; self.a7 = 7
        self.a8 = 8; self.a9 = 9
old_list = [None] * 4
old_dict = {}
old_set = set()
old_box = Box()
old_dq = deque(maxlen=4)
old_hq = []
def mk_cell():
    v = "init"
    def setv(x):
        nonlocal v
        v = x
    def getv(): return v
    return setv, getv
set_c, get_c = mk_cell()
gc.collect()  # promote all containers to OLD generation!
for i in range(40):
    ys = f"young_{i}" + "_" + str(i * i)
    old_list[i % 4] = ys
    old_list.append(ys)
    old_dict[f"k{i % 5}"] = ys
    old_set.add(ys)
    old_box.a0 = ys
    old_box.a9 = ys
    old_dq.append(ys)
    old_dq.appendleft(ys)
    heapq.heappush(old_hq, ys)
    if len(old_hq) > 5: heapq.heapreplace(old_hq, ys)
    set_c(ys)
    # Allocate nursery churn to force minor GCs while OLD holds YOUNG!
    _ = [[j, f"junk_{j}"] for j in range(120)]
gc.collect()
print("SS3:", old_list[3], old_list[-1], old_dict["k4"], old_box.a0 == old_box.a9, get_c(), len(old_dq), len(old_hq), ("young_39_1521" in old_set))

# 4. MRO & Shape cache invalidation on dynamic class mutation + weakref clearing
class Dyn:
    def val(self): return 1
d = Dyn()
r1 = [d.val() for _ in range(30)]
Dyn.val = lambda self: 2
r2 = [d.val() for _ in range(30)]
class WObj: pass
wo = WObj()
wr = weakref.ref(wo)
del wo
gc.collect()
print("SS4:", r1[-1], r2[-1], wr() is None)
"""),
]


def run_cmd(cmd, stdin_data=None):
    return subprocess.run(
        cmd,
        input=stdin_data,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        timeout=30,
    )


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bin", required=True, help="Path to chai binary")
    ap.add_argument("--qemu", default="", help="Optional QEMU user-mode emulator")
    ap.add_argument("--filter", default="", help="Substring filter on test names")
    args = ap.parse_args()

    chai_cmd = ([args.qemu] if args.qemu else []) + [args.bin]
    passed = 0
    failed = 0

    for name, code in TESTS:
        if args.filter and args.filter not in name:
            continue
        py_res = run_cmd([sys.executable, "-c", code])
        ch_res = run_cmd(chai_cmd + ["-c", code])
        if py_res.returncode != 0:
            print(f"TEST BUG [{name}]: CPython failed: {py_res.stderr.decode()}")
            failed += 1
            continue
        if ch_res.returncode != 0 or ch_res.stdout != py_res.stdout:
            print(f"FAIL [{name}]:")
            print(f"  exit: chai={ch_res.returncode} py={py_res.returncode}")
            print(f"  py   stdout: {py_res.stdout!r}")
            print(f"  chai stdout: {ch_res.stdout!r}")
            if ch_res.stderr:
                print(f"  chai stderr: {ch_res.stderr.decode(errors='replace')}")
            failed += 1
        else:
            passed += 1

    # CLI & safety tests
    if not args.filter or "cli_" in args.filter:
        # 1. Stdin '-'
        r = run_cmd(chai_cmd + ["-"], stdin_data=b"print(6 * 7)\n")
        if r.returncode == 0 and r.stdout == b"42\n":
            passed += 1
        else:
            print(f"FAIL [cli_stdin]: rc={r.returncode} out={r.stdout!r} err={r.stderr!r}")
            failed += 1

        # 2. File execution
        with tempfile.NamedTemporaryFile("w", suffix=".py", delete=False) as tf:
            tf.write("print('from-file', 2 + 3)\n")
            path = tf.name
        try:
            r = run_cmd(chai_cmd + [path])
            if r.returncode == 0 and r.stdout == b"from-file 5\n":
                passed += 1
            else:
                print(f"FAIL [cli_file]: rc={r.returncode} out={r.stdout!r} err={r.stderr!r}")
                failed += 1
        finally:
            os.unlink(path)

        # 3. Uncatchable fuel exhaustion (cannot escape via try/except)
        r = run_cmd(chai_cmd + ["--fuel", "5000", "-c", "try:\n    while True: pass\nexcept Exception:\n    print('ESCAPED')"])
        if r.returncode != 0 and b"ESCAPED" not in r.stdout and b"FuelExhausted" in r.stderr:
            passed += 1
        else:
            print(f"FAIL [cli_fuel]: rc={r.returncode} out={r.stdout!r} err={r.stderr!r}")
            failed += 1

        # 4. Disassembler --disasm (also verifies integer constant folding + ADD)
        r = run_cmd(chai_cmd + ["--disasm", "-c", "x = 1 + 2; y = x + 3"])
        if r.returncode == 0 and b"LOAD_INT R0, 3" in r.stdout and b"ADD" in r.stdout and b"STORE_GLOBAL" in r.stdout:
            passed += 1
        else:
            print(f"FAIL [cli_disasm]: rc={r.returncode} out={r.stdout!r} err={r.stderr!r}")
            failed += 1

        # 5. Syntax error fails cleanly with non-zero exit
        r = run_cmd(chai_cmd + ["-c", "def broken(:"])
        if r.returncode != 0 and b"SyntaxError" in r.stderr:
            passed += 1
        else:
            print(f"FAIL [cli_syntax_err]: rc={r.returncode} out={r.stdout!r} err={r.stderr!r}")
            failed += 1

        # 6. Audit crash/overflow regressions: list * huge, >256 consts + def, u64 int wrap, bad flags
        r = run_cmd(chai_cmd + ["-c", "x = [1] * (2**32 + 1)"])
        if r.returncode != 0 and r.returncode != -11 and r.returncode != 139:
            passed += 1
        else:
            print(f"FAIL [audit_list_mul_ovf]: rc={r.returncode} err={r.stderr!r}")
            failed += 1

        many_consts = "\n".join(f"x{i} = {i + 100000}" for i in range(270)) + "\ndef f(): return 77\nprint(f())\n"
        r = run_cmd(chai_cmd + ["-"], stdin_data=many_consts.encode())
        if r.returncode == 0 and r.stdout == b"77\n":
            passed += 1
        else:
            print(f"FAIL [audit_270_consts_def]: rc={r.returncode} out={r.stdout!r} err={r.stderr!r}")
            failed += 1

        r = run_cmd(chai_cmd + ["-c", "print(18446744073709551616)"])
        if r.returncode == 0 and r.stdout == b"18446744073709551616\n":
            passed += 1
        else:
            print(f"FAIL [audit_lex_bigint]: rc={r.returncode} out={r.stdout!r} err={r.stderr!r}")
            failed += 1

        r = run_cmd(chai_cmd + ["-c", "print(int('18446744073709551616'))"])
        if r.returncode == 0 and r.stdout == b"18446744073709551616\n":
            passed += 1
        else:
            print(f"FAIL [audit_int_str_bigint]: rc={r.returncode} out={r.stdout!r} err={r.stderr!r}")
            failed += 1

        r = run_cmd(chai_cmd + ["-c", "print(round(float('inf')))"])
        if r.returncode != 0 and b"OverflowError" in r.stderr:
            passed += 1
        else:
            print(f"FAIL [audit_round_inf]: rc={r.returncode} out={r.stdout!r} err={r.stderr!r}")
            failed += 1

        r = run_cmd(chai_cmd + ["-c", "x = '\\x1'"])
        if r.returncode != 0 and b"SyntaxError" in r.stderr:
            passed += 1
        else:
            print(f"FAIL [audit_short_hex_escape]: rc={r.returncode} err={r.stderr!r}")
            failed += 1

        r = run_cmd(chai_cmd + ["-c", "try:\n    pass\nelse:\n    pass\nfinally:\n    pass"])
        if r.returncode != 0 and b"SyntaxError" in r.stderr:
            passed += 1
        else:
            print(f"FAIL [audit_try_else_no_except]: rc={r.returncode} err={r.stderr!r}")
            failed += 1

        r = run_cmd(chai_cmd + ["--fuel", "10abc", "-c", "print(1)"])
        if r.returncode == 2 and b"\x00" not in r.stderr:
            passed += 1
        else:
            print(f"FAIL [audit_cli_bad_fuel]: rc={r.returncode} err={r.stderr!r}")
            failed += 1

        # 7. M1 compile/parse error audit regressions
        for tag, bad_src in [
            ("m1_fstr_garbage", 'print(f"{1 2}")'),
            ("m1_fstr_bad_conv", 'print(f"{1!x}")'),
            ("m1_dup_kw_syntax", 'def h(**kw): return kw\nh(a=1, a=2)'),
        ]:
            r = run_cmd(chai_cmd + ["-c", bad_src])
            if r.returncode != 0 and b"SyntaxError" in r.stderr:
                passed += 1
            else:
                print(f"FAIL [{tag}]: rc={r.returncode} out={r.stdout!r} err={r.stderr!r}")
                failed += 1

    label = f"{args.bin}" + (f" ({args.qemu})" if args.qemu else " (native)")
    print(f"Conformance [{label}]: {passed} passed, {failed} failed")
    sys.exit(0 if failed == 0 else 1)


if __name__ == "__main__":
    main()
