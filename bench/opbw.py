#!/usr/bin/env python3
"""opbw.py PROFILE [MIN_US]: memory speed of the matrix steps in a GGML_VK_PERF_LOGGER profile, from weight sizes and times.
Takes the single-token steps (no batch=), averages each operation over them. Weights only; activations are small for n<=8."""
import re, sys, collections
BPW = {"q4_0": 18/32, "q4_K": 144/256, "q5_K": 176/256, "q6_K": 210/256, "q8_0": 34/32, "iq3_s": 110/256, "iq4_xs": 136/256,
       "f16": 2, "bf16": 2, "f32": 4, "q3_K": 110/256, "q2_K": 84/256}
pat = re.compile(r"^(.*?(MUL_MAT(?:_ID)?_VEC) (\w+) m=(\d+) n=(\d+) k=(\d+)(?: n_expert=(\d+))?(?: batch=(\d+))?): (\d+) x ([\d.]+) us")
acc = collections.defaultdict(lambda: [0, 0.0])
for line in open(sys.argv[1], errors="replace"):
    m = pat.match(line.strip())
    if not m or m.group(9) is None:
        continue
    name, kind, t, mm, n, k, ne, batch, cnt, avg = m.groups()
    if batch or (kind == "MUL_MAT_VEC" and n != "1"):  # several tokens at once: skip
        continue
    a = acc[name]; a[0] += int(cnt); a[1] += int(cnt) * float(avg)
rows = []
for name, (cnt, tot) in acc.items():
    m = pat.match(name + ": 1 x 1 us"); _, kind, t, mm, n, k, ne, _, _, _ = m.groups()
    if t not in BPW:
        continue
    experts = int(n) if kind == "MUL_MAT_ID_VEC" else 1
    mb = int(mm) * int(k) * BPW[t] * experts / 1e6
    avg = tot / cnt
    rows.append((avg, mb, mb / avg * 1e3, name))  # MB per microsecond x 1000 = GB/s
print(f"{'avg us':>9} {'MB':>8} {'GB/s':>6}  operation")
for avg, mb, gbs, name in sorted(rows, reverse=True)[:15]:
    if avg >= (float(sys.argv[2]) if len(sys.argv) > 2 else 50):
        print(f"{avg:9.1f} {mb:8.2f} {gbs:6.1f}  {name}")
