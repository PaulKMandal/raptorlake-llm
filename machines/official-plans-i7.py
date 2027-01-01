#!/usr/bin/env python3
"""official-plans-i7.py: runs with the official model files (owner, 2027-01-01: 4 setups, 6 rounds, short and long), after machines/plans-i7.py.
From each round plan final2-rN-{short,long}-MODEL-i7-1370p.json it takes Full, "C app as shipped, new Mesa", plain and newest llama.cpp on graphics
in the same image, and only swaps the model file: bench/plans/official-rN-{short,long}-MODEL-i7-1370p.json. qwen36-iq4 plain and newest on long
texts (the hang) go to official-hang-qwen36-iq4-i7-1370p.json, run last. Files (under ~/.local/share/webui-local/models/official/):
  lfm25: LiquidAI/LFM2.5-24B-A2B-GGUF, LFM2.5-24B-A2B-Q4_K_M.gguf, as published
  qwen36-iq4: Q4_K_M made here with llama.cpp from the official Qwen/Qwen3.6-35B-A3B (BF16), MTP layers kept, no calibration"""
import json, os
here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../bench/plans"); S = "-i7-1370p"
FILE = {"lfm25": "/models/official/LFM2.5-24B-A2B-Q4_K_M.gguf", "qwen36-iq4": "/models/official/Qwen3.6-35B-A3B-Q4_K_M.gguf"}
KEEP = ("Full", "C app as shipped, new Mesa", "llama.cpp, graphics, same image", "newest llama.cpp, graphics, same image")
HANG = KEEP[2:]
def swap(v, f):
    v = json.loads(json.dumps(v)); a = v["args"]; a[a.index("-m") + 1] = f; return v
for m, f in FILE.items():
    hang = {}
    for t in range(6):
        for k in ("short", "long"):
            p = json.load(open(f"{here}/final2-r{t}-{k}-{m}{S}.json"))
            if k == "long" and m == "qwen36-iq4":
                hang.update({n: swap(v, f) for n, v in json.load(open(f"{here}/final2-hang-{m}{S}.json")).items()})
            out = {n: swap(p[n], f) for n in KEEP if n in p}
            json.dump(out, open(f"{here}/official-r{t}-{k}-{m}{S}.json", "w"), indent=1)
            if t == 0: print(m, k, list(out))
    if hang:
        json.dump(hang, open(f"{here}/official-hang-{m}{S}.json", "w"), indent=1); print(m, "last:", list(hang))
