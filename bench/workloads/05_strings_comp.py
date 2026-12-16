def run():
    words = [
        "alpha", "bravo", "charlie", "delta", "echo",
        "foxtrot", "golf", "hotel", "india", "juliet",
    ]
    checksum = 0
    for r in range(800):
        line = ",".join([w + ":" + str((r + i) % 97) for i, w in enumerate(words)])
        parts = line.split(",")
        filtered = [p[1:-1] + "|" + p[::-1] for p in parts if len(p) > 7]
        joined = ";".join(filtered)
        tokens = joined.split(";")
        for t in tokens:
            checksum += len(t) * 13 + ord(t[0]) + ord(t[-1])
    return checksum


print(run())
