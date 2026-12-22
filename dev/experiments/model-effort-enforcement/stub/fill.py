"""About 28,000 characters of CI log, different at each step, the same in every session."""
import random
import sys

r = random.Random(int(sys.argv[1]))
words = "parser index cart invoice tax order export sync queue cache report page filter date total".split()
size, n = 0, 0
print("CI is running. Log so far:")
while size < 28000:
    n += 1
    line = "%05d %s test_%s_%s_%d (%d ms) %s:%d" % (
        n, r.choice(("PASS", "PASS", "PASS", "SKIP")), r.choice(words), r.choice(words),
        r.randrange(1000), r.randrange(900), "tests/%s_%s.py" % (r.choice(words), r.choice(words)),
        r.randrange(1, 800))
    size += len(line) + 1
    print(line)
