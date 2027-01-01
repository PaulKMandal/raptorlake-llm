#!/usr/bin/env python3
"""Writes the plans of the shorter design (ABLATION.md), from those of turns 1 and 2: bench/plans/final2-{short,long,long-box}-MODEL.json.
"Full" is the setup with the writing fixes (image :final2); "minus writing fixes" is "Full" of turns 1 and 2, unchanged, and joins old and new data.
plans2.py [DRAFTS [SUFFIX]]: draft tokens of the new setup (2); SUFFIX of another computer, such as i7-1370p.
Not run again: on long texts what failed in both long rounds of turns 1 and 2, on short texts what failed in all four short ones."""
import copy, json, os, sys
here = os.path.dirname(os.path.abspath(__file__)); n = sys.argv[1] if len(sys.argv) > 1 else "2"
SUF = "-" + sys.argv[2] if len(sys.argv) > 2 else ""
NEW = {"localhost/webui-local-models:final": "localhost/webui-local-models:final2", "localhost/webui-local-models:final-oldmesa": "localhost/webui-local-models:final2-oldmesa"}


def failed(kind, m, rounds):
    """Setups that failed in every one of these rounds: cancelled work, or no answer (did not load, out of memory)."""
    bad, seen = {}, {}
    with open(f"{here}/../results/final-{kind}-{m}{SUF}.jsonl") as f:
        for r in map(json.loads, f):
            if r["round"] in rounds:
                seen.setdefault(r["name"], set()).add(r["round"])
                if r.get("cancelled") or not r.get("timings"):
                    bad.setdefault(r["name"], set()).add(r["round"])
    short = [k for k, v in seen.items() if v != set(rounds)]
    if short:
        sys.exit(f"{kind} {m}: rounds {rounds} are not complete for {short}")
    return {k for k, v in bad.items() if v == set(rounds)}


for m in ("qwen36-iq4", "lfm25"):
    NOT_LONG, NOT_SHORT = {m: failed("long", m, [0, 1])}, {m: failed("short", m, [0, 1, 2, 3])}
    with open(f"{here}/plans/final-{m}{SUF}.json") as f:
        old = json.load(f)
    new = {"minus writing fixes": copy.deepcopy(old["Full"])}
    for k, v in old.items():
        if k == "Full" or k.startswith("minus"):
            v = copy.deepcopy(v); v["image"] = NEW[v["image"]]
            if "--spec-draft-n-max" in v["args"] and k != "minus second draft token":
                v["args"][v["args"].index("--spec-draft-n-max") + 1] = n
            new[k] = v
    if n == "1":
        new.pop("minus second draft token", None)
    out = {"short": {k: v for k, v in new.items() if k not in NOT_SHORT[m]}, "long": {k: v for k, v in new.items() if k not in NOT_LONG[m]},
           "long-box": {k: v for k, v in old.items() if k[:2] in ("A ", "B ", "C ", "D ", "E ") and k not in NOT_LONG[m]}}
    for k, p in out.items():
        with open(f"{here}/plans/final2-{k}-{m}{SUF}.json", "w") as f:
            json.dump(p, f, indent=1)
        print(m, k, len(p), list(p))
