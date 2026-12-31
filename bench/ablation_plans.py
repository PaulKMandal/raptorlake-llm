#!/usr/bin/env python3
"""Writes bench/plans/final-MODEL.json: the setups of ABLATION.md for bench/serve.py."""
import json, os
here = os.path.dirname(os.path.abspath(__file__))
FILES = {"qwen36-iq4": "/models/qwen3.6-iq4/Qwen3.6-35B-A3B-UD-IQ4_XS.gguf", "lfm25": "/models/lfm2.5/LFM2.5-24B-A2B-UD-Q4_K_XL.gguf"}
IMAGE = "localhost/webui-local-models:"
WAIT = {"GGML_VK_DISABLE_ASYNC": "1", "GGML_VK_MAX_IN_FLIGHT": "2"}


def app(tag, args, env=None):
    return {"build": "stock", "image": IMAGE + {"tuned": "final", "tuned-oldmesa": "final-oldmesa"}.get(tag, tag), "args": args, "env": env or {}}


for name, file in FILES.items():
    qwen = name == "qwen36-iq4"
    drafts = lambda n: ["--spec-type", "draft-mtp", "--spec-draft-n-max", str(n)] if qwen and n else []
    old = ["-m", file, *drafts(1)]
    base = lambda ub=2048, fa="on", n=2: ["-m", file, "-ngl", "99", "--fit", "on", "-c", "32768", "-ub", str(ub), "-fa", fa, *drafts(n)]
    p = {
        # out of the box; the arguments of A to C are what the app's own models.py wrote on this computer
        "A app as shipped": app("original", [*old, "-ngl", "99", "--fit", "on", "-ub", "512", "-fa", "off", "-c", "32768"]),
        "B app as shipped, processor": app("original", [*old, "--device", "none", "--fit", "on", "-ub", "512", "-fa", "on", "-t", "10", "-c", "32768"]),
        "C app as shipped, new Mesa": app("mesa26", [*old, "-ngl", "99", "--fit", "on", "-ub", "512", "-fa", "off", "-c", "32768"]),
        "D llama.cpp, graphics": {"build": "gcc-pin", "args": ["-m", file]},
        "D llama.cpp, processor": {"build": "gcc-pin", "args": ["-m", file, "--device", "none"]},
        "E newest llama.cpp, graphics": {"build": "newest", "args": ["-m", file]},
        "E newest llama.cpp, processor": {"build": "newest", "args": ["-m", file, "--device", "none"]},
        "Full": app("tuned", base(), WAIT),
        "minus new Mesa": app("tuned-oldmesa", base(), WAIT),
        "minus attention fix": app("tuned", base(), {**WAIT, "GGML_VK_DISABLE_FA_MATMUL": "1"}),
        "minus flash attention": app("tuned", base(fa="off"), WAIT),
        "minus waiting": app("tuned", base()),
        "minus large batches": app("tuned", base(ub=512), WAIT),
        "minus large batches and waiting": app("tuned", base(ub=512)),
    }
    if qwen:
        p["minus second draft token"] = app("tuned", base(n=1), WAIT)
        p["minus all draft tokens"] = app("tuned", base(n=0), WAIT)
    with open(f"{here}/plans/final-{name}.json", "w") as f:
        json.dump(p, f, indent=1)
    print(name, len(p), "setups")
