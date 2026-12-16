def run():
    state = 1234567
    checksum = 0
    for r in range(5):
        d = {}
        arr = []
        for i in range(2000):
            state = (state * 1664525 + 1013904223) & 0xFFFFFF
            val = state ^ (i * 17)
            d[i] = val
            arr.append(val)

        hits = 0
        for i in range(2000):
            state = (state * 1664525 + 1013904223) & 0xFFFFFF
            k = state % 2500
            v = d.get(k)
            if v is not None:
                hits += (v & 0xFFF)

        for i in range(0, 2000, 3):
            del d[i]

        arr.sort()
        checksum += hits + len(d) + arr[0] + arr[999] + arr[1999]
        for k in d:
            if k % 31 == 0:
                checksum += d[k] & 0xFFFF
    return checksum


print(run())
