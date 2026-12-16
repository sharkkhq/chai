def run():
    words = [
        "alpha", "bravo", "charlie", "delta", "echo",
        "foxtrot", "golf", "hotel", "india", "juliet",
        "kilo", "lima", "mike", "november", "oscar", "papa",
    ]
    checksum = 0

    for r in range(250):
        s1 = {w + f"_{i % 7}" for i, w in enumerate(words) if (i + r) % 3 != 0}
        s2 = {w + f"_{(i + r) % 7}" for i, w in enumerate(words) if (i * 2 + r) % 4 != 0}
        s3 = {w + f"_{(i * 3) % 7}" for i, w in enumerate(words) if len(w) >= 5}

        uni = s1 | s2
        inter = uni & s3
        diff = uni - s3
        sym = s1 ^ s2

        counts = {
            item: len(item) * 17 + ord(item[0]) + ord(item[-1]) + (r & 15)
            for item in (uni | sym)
        }

        ranked = sorted(counts.items(), key=lambda kv: (kv[1], kv[0]))
        formatted = [
            f"{idx}:{k}={v}:{len(inter)}/{len(diff)}/{len(sym)}"
            for idx, (k, v) in enumerate(ranked)
        ]

        for line in formatted:
            checksum = (checksum * 33 + len(line) + ord(line[0]) + ord(line[-1])) & 0xFFFFFFFF

    return checksum


print(run())
