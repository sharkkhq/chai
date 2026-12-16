import json
import hashlib
import math
import itertools

# 1. Generator pipeline (yield + yield from + itertools)
def gen_fib():
    a, b = 0, 1
    while True:
        yield a
        a, b = b, a + b

fibs = list(itertools.islice(gen_fib(), 60))

# 2. Native JSON serialize + parse stress
records = [{"id": i, "v": i * 3 + 1, "ok": (i % 2 == 0), "tag": f"item_{i}"} for i in range(400)]
blob = json.dumps(records)
parsed = json.loads(blob)

# 3. Native FIPS 180-4 SHA-256 + math
digest = hashlib.sha256(blob.encode("utf-8")).hexdigest()
acc = 0.0
for k in range(1, 2001):
    acc += math.sin(k * 0.01) * math.cos(k * 0.01)

print(len(parsed), parsed[-1]["tag"], fibs[-1], digest[:16], round(acc, 6))
