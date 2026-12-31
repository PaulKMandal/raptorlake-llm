#!/bin/bash
# start-final.sh LOG: after stage19 (writing LOG), starts bench/final.sh as the user service llm-final if the long run is valid and kept its gain
cd "$(dirname "$0")/.." || exit 1
n=0; until grep -q '^\[exited with code' "$1"; do sleep 5; n=$((n+5)); [ $n -lt 5400 ] || exit 1; done
python3 - <<'PY' || { echo "GATE FAILED, final tests not started"; exit 1; }
import json, sys
sys.path.insert(0, "bench")
from analyse import why_not
r = {}
for f in ("results/21-heads-long-lfm25.jsonl", "results/21-heads-lfm25.jsonl"):
    for l in open(f):
        d = json.loads(l)
        if why_not(d):
            sys.exit(f"{f}: {d['name']}: {why_not(d)}")
        r[(f, d["name"])] = d["timings"]["prompt_per_second"]
new, old = r[("results/21-heads-long-lfm25.jsonl", "Full")], r[("results/21-heads-long-lfm25.jsonl", "minus attention fix")]
print(f"lfm25 long: Full {new:.1f}, minus attention fix {old:.1f}")
sys.exit(0 if new > 1.05 * old else "the gain on long prompts is gone")
PY
podman tag localhost/webui-local-models:tuned localhost/webui-local-models:final
sed -i 's/IMAGE + tag/IMAGE + {"tuned": "final", "tuned-oldmesa": "final-oldmesa"}.get(tag, tag)/' bench/ablation_plans.py
podman tag localhost/webui-local-models:tuned-oldmesa localhost/webui-local-models:final-oldmesa; bench/ablation_plans.py
rm -rf bench/__pycache__; MSG="Freeze for the final tests" dev/autosave.sh | head -1
systemd-run --user --unit llm-final --collect --property=StandardOutput=append:"$PWD/results/final.log" --property=StandardError=append:"$PWD/results/final.log" "$PWD/bench/final.sh" && echo "final tests started"
