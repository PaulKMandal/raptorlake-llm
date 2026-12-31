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
        d = json.loads(line)
        if "failed" in d:
            print(f"{d['name']:30} FAILED: {d['failed'][-90:]!r}"); continue
        t = d["timings"]
        rows[d["name"]].append((t["prompt_per_second"], t["predicted_per_second"], t.get("draft_n_accepted") or 0, t.get("draft_n") or 0))
        replies[d["ask"]].setdefault(d["reply"], set()).add(d["name"])
    print("##", plan)
    for name, v in sorted(rows.items(), key=lambda x: -S.median(r[1] for r in x[1])):
        r, w, a, n = zip(*v)
        print(f"{name:30} read {S.median(r):6.1f} ({min(r):.1f}-{max(r):.1f})  write {S.median(w):5.2f} ({min(w):.2f}-{max(w):.2f})  drafts {sum(a)}/{sum(n)}  n={len(v)}")
    joules = collections.defaultdict(list)
    for line in open(path):
        d = json.loads(line)
        if d.get("power"):
            joules[d["name"]].append(d["power"])
    for name, p in joules.items():
        m = lambda f: S.median(f(x) for x in p)
        print(f"{name:30} joules/token read {m(lambda x: x['read_j_per_token']):.3f} write {m(lambda x: x['write_j_per_token']):.2f}  "
              f"chip watts read {m(lambda x: x['read_w']['chip']):.1f} write {m(lambda x: x['write_w']['chip']):.1f} idle {m(lambda x: x['idle_w']['chip']):.1f}  n={len(p)}")
    for ask, groups in replies.items():
        print(f"  same reply to {ask}:", " | ".join(", ".join(sorted(g)) for g in groups.values()))
