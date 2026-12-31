#!/usr/bin/env python3
"""Tokens of every held-out text for both models, with the final setup's server. Fails if one would not fit a 32,768 token context."""
import glob, json, os, subprocess, sys
import serve
ok = True
for model in ("qwen36-iq4", "lfm25"):
    with open(f"{serve.here}/plans/final-{model}.json") as f:
        full = json.load(f)["Full"]
    subprocess.run(["podman", "rm", "-f", serve.NAME], capture_output=True)
    serve.start(full)
    for path in sorted(glob.glob(os.path.expanduser("~/llm-work/heldout/*.txt"))):
        with open(path) as f:
            n = len(serve.call("/tokenize", {"content": f.read()})["tokens"])
        good = 1500 <= n <= 3000 if "short" in path else 20000 <= n <= 30000
        ok = ok and good
        print(model, os.path.basename(path), n, "" if good else "OUT OF RANGE", flush=True)
    subprocess.run(["podman", "rm", "-f", serve.NAME], capture_output=True)
sys.exit(0 if ok else 1)
