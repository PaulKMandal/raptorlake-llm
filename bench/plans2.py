#!/usr/bin/env python3
"""Writes the plans of the shorter design (ABLATION.md), from those of turns 1 and 2: bench/plans/final2-{short,long,long-box}-MODEL.json.
"Full" is the setup with the writing fixes (image :final2); "minus writing fixes" is "Full" of turns 1 and 2, unchanged, and joins old and new data.
plans2.py [DRAFTS]: draft tokens of the new setup (2)."""
import copy, json, os, sys
here = os.path.dirname(os.path.abspath(__file__)); n = sys.argv[1] if len(sys.argv) > 1 else "2"
NEW = {"localhost/webui-local-models:final": "localhost/webui-local-models:final2", "localhost/webui-local-models:final-oldmesa": "localhost/webui-local-models:final2-oldmesa"}
# not on long texts: cancelled work in both long rounds, or the model did not load or ran out of memory in both
NOT_LONG = {"qwen36-iq4": {"minus new Mesa", "minus attention fix", "minus waiting", "A app as shipped", "D llama.cpp, graphics", "E newest llama.cpp, graphics"},
            "lfm25": {"minus new Mesa", "minus waiting", "A app as shipped"}}
NOT_SHORT = {"qwen36-iq4": {"minus new Mesa"}, "lfm25": set()}   # never loaded
for m in NOT_LONG:
    with open(f"{here}/plans/final-{m}.json") as f:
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
        with open(f"{here}/plans/final2-{k}-{m}.json", "w") as f:
            json.dump(p, f, indent=1)
        print(m, k, len(p), list(p))
