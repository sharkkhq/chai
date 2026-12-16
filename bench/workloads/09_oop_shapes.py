class Vec2:
    __match_args__ = ("x", "y")

    def __init__(self, x, y):
        self.x = x
        self.y = y

    @property
    def mag2(self):
        return self.x * self.x + self.y * self.y

    def __add__(self, other):
        return Vec2(self.x + other.x, self.y + other.y)

    def shift(self, dx, dy):
        self.x = (self.x + dx) & 0x3FF
        self.y = (self.y + dy) & 0x3FF


class Node:
    __match_args__ = ("tag", "vec", "weight")

    def __init__(self, tag, vec, weight):
        self.tag = tag
        self.vec = vec
        self.weight = weight
        self.hits = 0

    @property
    def score(self):
        return self.vec.mag2 + self.weight + self.hits


def dispatch(item):
    match item:
        case Node("add", Vec2(x, y), w):
            item.hits += 1
            return x * 3 + y * 5 + w + item.score
        case Node("scale", Vec2(x, y), w):
            item.hits += 2
            return (x + y) * w + item.hits
        case [Vec2(x1, y1), Vec2(x2, y2)]:
            return (x1 - x2) * (x1 - x2) + (y1 - y2) * (y1 - y2)
        case [a, b, c]:
            return a * 7 + b * 11 + c * 13
        case Vec2(x, y):
            return x * 17 + y * 19
        case _:
            return 1


def run():
    checksum = 0
    acc = Vec2(1, 2)

    for i in range(1500):
        a = Vec2((i * 3 + 1) & 0xFF, (i * 5 + 2) & 0xFF)
        b = Vec2((i * 7 + 3) & 0xFF, (i * 11 + 4) & 0xFF)
        c = a + b
        c.shift(i & 7, (i >> 2) & 7)
        acc = acc + Vec2(c.x & 0x1F, c.y & 0x1F)
        acc.x &= 0xFFF
        acc.y &= 0xFFF

        n1 = Node("add", c, (i & 15) + 1)
        n2 = Node("scale", acc, (i & 7) + 2)

        v = dispatch(n1)
        v += dispatch(n2)
        v += dispatch([a, b])
        v += dispatch([i & 31, (i >> 1) & 31, (i >> 2) & 31])
        v += dispatch(c)

        checksum = (checksum * 31 + v + n1.hits + n2.score + acc.mag2) & 0xFFFFFFFF

    return checksum


print(run())
