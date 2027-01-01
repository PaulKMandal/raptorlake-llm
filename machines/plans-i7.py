#!/usr/bin/env python3
"""plans-i7.py: the i7's additions (machines/i7-plan.md), after bench/plans2.py, plans2-late.py, plans2-failed.py and plans2-rounds.py.
Adds these to every round plan bench/plans/final2-rN-{short,long}-MODEL-i7-1370p.json:
  newest llama.cpp (7d9b57b) plain in the same image (:newest-mesa26), graphics and processor; plain llama.cpp on the processor in :mesa26;
  the app as shipped on the processor (B).
The graphics runs of qwen36-iq4 on long texts (plain and newest, same image) aren't added: they hung this laptop, so they go into
final2-hang-qwen36-iq4-i7-1370p.json, run last. Also writes final2-turn3-short-MODEL-i7-1370p.json (old D and E, ORDERS.md 04:20) and moves
qwen36-iq4 graphics out of final2-long-box-late-qwen36-iq4-i7-1370p.json into final2-long-box-hang-qwen36-iq4-i7-1370p.json.
Running it twice changes nothing."""
import json, os
here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../bench/plans"); S = "-i7-1370p"
load = lambda n: json.load(open(f"{here}/{n}.json"))
save = lambda n, p: json.dump(p, open(f"{here}/{n}.json", "w"), indent=1)
B, P = "B app as shipped, processor", "llama.cpp, graphics, same image"
NG, PP, NP = "newest llama.cpp, graphics, same image", "llama.cpp, processor, same image", "newest llama.cpp, processor, same image"
NEWEST, MESA26 = "localhost/webui-local-models:newest-mesa26", "localhost/webui-local-models:mesa26"
total = 0
for m in ("qwen36-iq4", "lfm25"):
    box, plain = load(f"final-{m}{S}"), load(f"final2-plain-{m}")
    model = plain[P]["args"][:2]
    assert plain[P]["image"] == MESA26 and plain[P]["args"] == model, plain
    extra = {NG: {"build": "stock", "image": NEWEST, "args": model, "env": {}},
             PP: {"build": "stock", "image": MESA26, "args": [*model, "--device", "none"], "env": {}},
             NP: {"build": "stock", "image": NEWEST, "args": [*model, "--device", "none"], "env": {}},
             B: box[B]}
    for t in range(6):
        for k in ("short", "long"):
            n = f"final2-r{t}-{k}-{m}{S}"; p = load(n)
            add = dict(extra)
            if k == "long" and m == "qwen36-iq4":
                add.pop(NG); assert P not in p
            for name, v in add.items():
                assert p.get(name, v) == v, (n, name)
                p[name] = v
            save(n, p); total += len(p)
    if m == "qwen36-iq4":
        save(f"final2-hang-{m}{S}", {P: plain[P], NG: extra[NG]})
        late = load(f"final2-long-box-late-{m}{S}")  # turn 3 without gaps (ORDERS.md 04:28): D and E graphics from the old plan, last
        save(f"final2-long-box-hang-{m}{S}", {k: box[k] for k in ("D llama.cpp, graphics", "E newest llama.cpp, graphics")})
        save(f"final2-long-box-late-{m}{S}", {k: v for k, v in late.items() if not k.endswith("graphics")})
    save(f"final2-turn3-short-{m}{S}", {k: v for k, v in box.items() if k[:2] in ("D ", "E ")})
    print(m, "round plans:", list(load(f"final2-r0-long-{m}{S}")))
print(total, "runs in six rounds")
