#!/usr/bin/env python3
"""Shows results of bench/serve.py: bench/show.py PLAN-NAME ... Median over questions and rounds, and whether replies agree."""
import collections, json, os, statistics as S, sys
here = os.path.dirname(os.path.abspath(__file__))
for plan in sys.argv[1:]:
    path = f"{here}/../results/{plan}.jsonl"
    if not os.path.exists(path):
        print("##", plan, "has no results yet"); continue
    rows, replies = collections.defaultdict(list), collections.defaultdict(dict)
    for line in open(path):
        d = json.loads(line); t = d["timings"]
        rows[d["name"]].append((t["prompt_per_second"], t["predicted_per_second"], t.get("draft_n_accepted") or 0, t.get("draft_n") or 0))
        replies[d["ask"]].setdefault(d["reply"], set()).add(d["name"])
    print("##", plan)
    for name, v in sorted(rows.items(), key=lambda x: -S.median(r[1] for r in x[1])):
        r, w, a, n = zip(*v)
        print(f"{name:30} read {S.median(r):6.1f} ({min(r):.1f}-{max(r):.1f})  write {S.median(w):5.2f} ({min(w):.2f}-{max(w):.2f})  drafts {sum(a)}/{sum(n)}  n={len(v)}")
    for ask, groups in replies.items():
        print(f"  same reply to {ask}:", " | ".join(", ".join(sorted(g)) for g in groups.values()))
