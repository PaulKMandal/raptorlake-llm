#!/usr/bin/env python3
"""plans2-late.py [SUFFIX]: takes the plain and newest llama.cpp setups out of bench/plans/final2-long-box-MODEL.json, unchanged, into
final2-long-box-late-MODEL.json. They stay round 3 runs (same text, same results file) but run last. Running it twice changes nothing."""
import json, os, sys
here = os.path.dirname(os.path.abspath(__file__)); S = "-" + sys.argv[1] if len(sys.argv) > 1 else ""
for m in ("qwen36-iq4", "lfm25"):
    f, g = (f"{here}/plans/final2-long-box{x}-{m}{S}.json" for x in ("", "-late")); p = json.load(open(f))
    late = {k: v for k, v in p.items() if k[:2] in ("D ", "E ")}
    if late:
        json.dump(late, open(g, "w"), indent=1); json.dump({k: v for k, v in p.items() if k not in late}, open(f, "w"), indent=1)
    print(m, "round 3:", list(json.load(open(f))), "| last:", list(json.load(open(g))))
