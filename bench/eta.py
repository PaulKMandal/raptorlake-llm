#!/usr/bin/env python3
"""eta.py: when the frozen list (ABLATION.md) ends, from measured run times; without pauses."""
import json, os, statistics as st, time
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
def L(f):
    try: return [json.loads(l) for l in open(f"results/{f}.jsonl")]
    except FileNotFoundError: return []
OV, t = 65, time.time(); K = ("prose", "code", "chat")
SAME = {"minus writing fixes": "Full", "llama.cpp, graphics, same image": "D llama.cpp, graphics"}
def est(m, k, n, text):
    for rows, name in ((L(f"final2-{k}-{m}"), n), (L(f"final-{k}-{m}"), SAME.get(n, n))):
        r = [(x["text"], (x["timings"]["prompt_ms"] + x["timings"]["predicted_ms"]) / 1000) for x in rows if x["name"] == name and x.get("timings")]
        v = [d for a, d in r if a.startswith(text)] or [d for _, d in r]
        if v: return st.mean(v) + OV
    return OV
show = lambda s: print(time.strftime("%a %H:%M", time.localtime(t)), s)
M = ("qwen36-iq4", "lfm25")
for r in range(6):
    for m in M:
        for k in ("short", "long"):
            have = {x["name"] for x in L(f"final2-{k}-{m}") if x["round"] == r}
            t += sum(est(m, k, n, K[r % 3]) for n in json.load(open(f"bench/plans/final2-r{r}-{k}-{m}.json")) if n not in have)
    show(f"round {r+1}")
for r in (0, 1):
    for m in M: t += sum(est(m, "long", n, K[r]) for n in json.load(open(f"bench/plans/final2-long-failed-{m}.json")))
show("variants that failed before")
t += 90*60; show("15 against 20 W"); t += 100*60; show("quality"); t += 140*60; show("smaller models")
for w in ("graphics", "processor"):
    for m in M:
        for n in json.load(open(f"bench/plans/final-{m}.json")):
            if n[:2] in ("D ", "E ") and n.endswith(w): t += est(m, "short", n, "code") + est(m, "short", n, "chat") + (0 if w == "graphics" and m[0] == "q" else est(m, "long", n, "chat"))
    show(f"turn 3, {w}")
