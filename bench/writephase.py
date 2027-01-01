#!/usr/bin/env python3
"""writephase.py FILE...: per reply of bench/writespeed.py, the writing phase only (after the first token):
ms per token, graphics clock, share of samples with the PL1 throttle flag, chip and graphics watts."""
import json, sys, statistics as st
for fn in sys.argv[1:]:
    for l in open(fn):
        d = json.loads(l); t1 = d["start"] + d["first_token_s"]
        s = [x for x in d["samples"] if x["t"] > t1 + 1 and x["mhz"]]
        w = [x["w"] for x in s if x["w"]]
        print(f"{fn.split('speed-')[-1]:22} {d['timings']['predicted_n']:5} tok {d['timings']['predicted_per_token_ms']:6.1f} ms/tok | writing: "
              f"{st.median(x['mhz'] for x in s):5.0f} MHz (min {min(x['mhz'] for x in s)}, max {max(x['mhz'] for x in s)})  "
              f"pl1 {sum(x['pl1'] or 0 for x in s)/len(s):4.0%}  chip {st.mean(x['chip'] for x in w):5.1f} W  graphics {st.mean(x.get('graphics',0) for x in w):5.1f} W")
