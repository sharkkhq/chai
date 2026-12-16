def run():
    total = 0
    for i in range(500000):
        total += (i * 3 + 1) ^ (i >> 2)
    return total


print(run())
