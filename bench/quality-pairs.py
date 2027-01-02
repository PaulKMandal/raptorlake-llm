#!/usr/bin/env python3
"""quality-pairs.py FILE...: old (app) against new (write) build piece by piece, from the running perplexities that llama-perplexity prints."""
import math, re, statistics as S, sys
for path in sys.argv[1:]:
    D = {}
    for l in open(path):
        m = re.match(r"(.*), (app|write): ", l); v = [float(x) for x in re.findall(r"\[\d+\]([\d.]+)", l)]
        if m and v:
            c = [math.log(x) * (i + 1) for i, x in enumerate(v)]; D.setdefault(m[1], {})[m[2]] = [b - a for a, b in zip([0] + c, c)]
    print(path)
    for k, d in D.items():
        if len(d) == 2:
            x = [b - a for a, b in zip(d["app"], d["write"])]; se = S.stdev(x) / math.sqrt(len(x))
            print(f"  {k}: new {100*(math.exp(S.mean(x))-1):+.2f} % perplexity, +/- {200*se:.2f} (2 standard errors), worse in {sum(i > 0 for i in x)} of {len(x)} pieces")
