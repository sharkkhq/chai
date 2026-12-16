def factorial(n):
    res = 1
    for i in range(2, n + 1):
        res *= i
    return res


def run():
    mod1 = (1 << 256) - 189
    mod2 = (1 << 384) - 317
    checksum = 0

    for r in range(1, 55):
        f = factorial(320 + r * 4)
        base1 = ((f ^ (f >> 128)) + r * 65537 + 3) % mod1
        p1 = pow(base1, 65537, mod1)
        p2 = pow((p1 + r) % mod2, 1 << 96, mod2)

        q = f // (p1 | 1)
        rem = f % (p2 | 1)
        hi = q >> 64
        lo = rem & ((1 << 128) - 1)
        mixed = ((hi ^ lo) + (p1 & p2)) >> 32
        checksum = (checksum * 131 + (mixed & 0xFFFFFFFFFFFFFFFF)) & 0xFFFFFFFFFFFFFFFF

    return checksum


print(run())
