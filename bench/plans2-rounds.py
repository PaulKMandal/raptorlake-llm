#!/usr/bin/env python3
"""plans2-rounds.py [SUFFIX]: one plan per round, model and text length: bench/plans/final2-rN-{short,long}-MODEL.json (N = 0 to 5).
Every round holds our setup, its leave-one-outs, the app as shipped with the newer Mesa, and plain llama.cpp on graphics in the same image.
Exceptions: plain llama.cpp with qwen36-iq4 on long texts only in round 3 (it hung the graphics chip there; rounds 4 and 5 taken out by the user), and with a SUFFIX (another
computer) not at all there, because it hung the i7: separate plan, run last. The app on the processor: long chat text of round 2."""
import json, os, sys
here = os.path.dirname(os.path.abspath(__file__)); S = "-" + sys.argv[1] if len(sys.argv) > 1 else ""
load = lambda n: json.load(open(f"{here}/plans/{n}.json"))
B, C, P = "B app as shipped, processor", "C app as shipped, new Mesa", "llama.cpp, graphics, same image"
total = 0
for m in ("qwen36-iq4", "lfm25"):
    box, plain = load(f"final-{m}{S}"), load(f"final2-plain-{m}")
    for t in range(6):
        for k in ("short", "long"):
            p = {**load(f"final2-{k}-{m}{S}"), C: box[C], P: plain[P]}
            if k == "long" and m == "qwen36-iq4" and (t != 3 or S): del p[P]
            if k == "long" and t == 2: p[B] = box[B]
            json.dump(p, open(f"{here}/plans/final2-r{t}-{k}-{m}{S}.json", "w"), indent=1); total += len(p)
print(total, "runs in six rounds")
