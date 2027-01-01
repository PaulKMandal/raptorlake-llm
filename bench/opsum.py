#!/usr/bin/env python3
"""opsum.py PROFILE.txt [TOKENS]: from a log of GGML_VK_PERF_LOGGER, the median step of TOKENS tokens (default 1), by operation.
A step counts as writing when its largest MUL_MAT has that many columns; steps are told apart by their "Total time" line."""
import collections, re, statistics, sys
steps, cur = [], collections.defaultdict(float)
for l in open(sys.argv[1], errors="replace"):
    m = re.search(r"^\s*(?:\d+\.\S+ . )?(.+?): (\d+) x ([\d.]+) us(?: = ([\d.]+) us)?", l)
    if m:
        cur[m[1].strip()] += float(m[4] or float(m[2]) * float(m[3]))
    elif "Total time" in l and cur:
        steps.append(dict(cur)); cur = collections.defaultdict(float)
groups = collections.defaultdict(list)
for s in steps:
    groups[tuple(sorted(s))].append(s)
for names, g in sorted(groups.items(), key=lambda x: -len(x[1]))[: int(sys.argv[2]) if len(sys.argv) > 2 else 3]:
    med = {n: statistics.median(s[n] for s in g) / 1000 for n in names}
    print(f"## {len(g)} steps of this kind, {sum(med.values()):.1f} ms each")
    for n, t in sorted(med.items(), key=lambda x: -x[1])[:22]:
        print(f"{t:8.2f} ms  {n[:140]}")
