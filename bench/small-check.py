#!/usr/bin/env python3
"""small-check.py: results so far of the smaller models, before and after."""
import glob, json, os
for f in sorted(glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../results/small-*.jsonl")), key=os.path.getmtime):
    for r in map(json.loads, open(f)):
        t = r.get("timings") or {}; print(os.path.basename(f)[6:-6], r["text"][:5], r["name"].split(":")[0], "dropped", r.get("cancelled"), "tokens", t.get("prompt_n"), "read", round(t.get("prompt_per_second", 0), 1), "write", round(t.get("predicted_per_second", 0), 2),
            "total", round((t.get("prompt_ms", 0) + t.get("predicted_ms", 0)) / 1000), "s", repr((r.get("said") or r.get("failed") or "")[:60]))
