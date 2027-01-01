#!/usr/bin/env python3
"""plans2-failed.py [SUFFIX]: bench/plans/final2-long-failed-MODEL.json, the variants of the new setup that plans2.py leaves out of the long texts
because they failed there with the old setup. Out-of-the-box setups are not included: they did not change."""
import json, os, sys
here = os.path.dirname(os.path.abspath(__file__)); S = "-" + sys.argv[1] if len(sys.argv) > 1 else ""
NEW = {"localhost/webui-local-models:final": "localhost/webui-local-models:final2", "localhost/webui-local-models:final-oldmesa": "localhost/webui-local-models:final2-oldmesa"}
load = lambda n: json.load(open(f"{here}/plans/{n}{S}.json"))
for m in ("qwen36-iq4", "lfm25"):
    old, done = load(f"final-{m}"), load(f"final2-long-{m}")
    p = {k: {**v, "image": NEW[v["image"]]} for k, v in old.items() if k.startswith("minus") and k not in done and (S or k == "minus new Mesa")}  # first laptop: none that can hang the graphics
    with open(f"{here}/plans/final2-long-failed-{m}{S}.json", "w") as f:
        json.dump(p, f, indent=1)
    print(m, list(p))
