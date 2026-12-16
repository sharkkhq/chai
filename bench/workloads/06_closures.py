def make_linear(a, b):
    def f(x):
        return (a * x + b) & 0xFFFFF
    return f


def make_accumulator(start):
    acc = start
    def step(v):
        nonlocal acc
        acc = (acc + v) & 0xFFFFFFF
        return acc
    return step


def compose(f, g):
    def h(x):
        return f(g(x))
    return h


def run():
    f1 = make_linear(3, 7)
    f2 = make_linear(5, 11)
    f3 = compose(f1, f2)
    acc = make_accumulator(17)
    funcs = [f1, f2, f3]

    total = 0
    for i in range(15000):
        x = i & 0x3FF
        for fn in funcs:
            x = fn(x)
        total = acc(x)
    return total


print(run())
