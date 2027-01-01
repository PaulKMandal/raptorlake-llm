#!/usr/bin/env python3
"""check2.py: progress of the shorter final tests, problems, and the link check: "minus writing fixes" against "Full" of turns 1 and 2, same text."""
import json, os, statistics as st
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../results/")
def load(n):
    try:
        with open(R + n) as f: return [json.loads(l) for l in f]
    except FileNotFoundError: return []
v = lambda r, k: r["timings"][k + "_per_second"]
total = 0
for m in ("qwen36-iq4", "lfm25"):
    for k in ("short", "long", "long-failed"):
        new = load(f"final2-{k}-{m}.jsonl"); total += len(new)
        for r in new:
            if r.get("cancelled") or not r.get("timings") or not r.get("power"): print("PROBLEM", k, m, r["round"], r["name"], r.get("cancelled"), str(r.get("error"))[:80])
        if k == "long-failed": continue
        old = [r for r in load(f"final-{k}-{m}.jsonl") if r["name"] == "Full"]
        for r in new:
            if r["name"] == "minus writing fixes" and r.get("timings"):
                o = [x for x in old if x["text"] == r["text"] and x.get("timings")]; f = [x for x in new if x["round"] == r["round"] and x["name"] == "Full" and x.get("timings")]
                print(m, k, r["text"], "link:", *(f"{w} {v(r, w):.2f} against {st.mean(v(x, w) for x in o):.2f} ({100*(v(r, w)/st.mean(v(x, w) for x in o)-1):+.1f}%)" for w in ("prompt", "predicted") if o),
                      "| new setup writes", f"{v(f[0], 'predicted'):.2f}" if f else "-")
print(total, "of 237 runs")
