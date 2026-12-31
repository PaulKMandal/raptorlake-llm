#!/usr/bin/env python3
"""plans.py SUFFIX: the final plans for another computer, as bench/plans/final-MODEL-SUFFIX.json.
One difference: the shipped app gives llama.cpp one thread per core, so that number follows the processor (server/models.py, cores())."""
import glob, json, os, sys
here = os.path.dirname(os.path.abspath(__file__))
cores = str(len({open(p).read() for p in glob.glob("/sys/devices/system/cpu/cpu[0-9]*/topology/thread_siblings_list")}))
for model in ("qwen36-iq4", "lfm25"):
    with open(f"{here}/../bench/plans/final-{model}.json") as f:
        plan = json.load(f)
    changed = []
    for name, v in plan.items():
        if "-t" in v["args"]:
            v["args"][v["args"].index("-t") + 1] = cores; changed.append(name)
    with open(f"{here}/../bench/plans/final-{model}-{sys.argv[1]}.json", "w") as f:
        json.dump(plan, f, indent=1)
    print(model, len(plan), "setups, threads", cores, "in", changed)
