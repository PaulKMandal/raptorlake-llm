#!/usr/bin/env python3
"""Measures llama.cpp variants fairly on a laptop that throttles.

    bench/run.py PLAN.json [--rounds N] [--cool C]

PLAN is {"name": ["command", "arg", ...], ...}; every command must be a llama-bench call and gets "-o json" added.
Variants are interleaved over N rounds in shuffled order, so heat and battery drain hit all of them alike. Before
each run the processor has to cool to C degrees. Every sample goes to results/PLAN.jsonl with power and temperature
before and after; the summary shows medians, and the spread so that noise is not mistaken for a gain.
"""
import argparse, json, os, random, statistics, subprocess, sys, time

here = os.path.dirname(os.path.abspath(__file__))


def env():
    return json.loads(subprocess.run([here + "/env.sh"], capture_output=True, text=True, check=True).stdout)


def cool(limit, longest=180):
    start = time.time()
    while (env()["temp_c"] or 0) > limit and time.time() - start < longest:
        time.sleep(3)


def main():
    a = argparse.ArgumentParser()
    a.add_argument("plan"); a.add_argument("--rounds", type=int, default=3); a.add_argument("--cool", type=int, default=55)
    a = a.parse_args()
    with open(a.plan) as f:
        plan = json.load(f)
    out = os.path.join(here, "../results", os.path.basename(a.plan)[:-5] + ".jsonl")
    seen = {}
    for n in range(a.rounds):
        order = list(plan); random.shuffle(order)
        for name in order:
            cool(a.cool)
            before = env()
            p = subprocess.run([*plan[name], "-o", "json"], capture_output=True, text=True)
            after = env()
            try:
                rows = json.loads(p.stdout)
            except ValueError:
                rows = []
            if p.returncode or not rows:
                print(f"FAIL {name}: {p.stderr[-400:]}", flush=True)
            with open(out, "a") as f:
                f.write(json.dumps({"name": name, "round": n, "cmd": plan[name], "code": p.returncode,
                                    "before": before, "after": after, "rows": rows}) + "\n")
            for r in rows:
                test = f"read{r['n_prompt']}" if not r["n_gen"] else f"write{r['n_gen']}"
                if r.get("n_depth"):
                    test += f"@{r['n_depth']}"
                seen.setdefault((test, name), []).append(r["avg_ts"])
    for (test, name), v in sorted(seen.items(), key=lambda x: (x[0][0], -statistics.median(x[1]))):
        print(f"{test:14} {name:36} {statistics.median(v):8.2f} tok/s   {min(v):.2f} to {max(v):.2f}  n={len(v)}", flush=True)


if __name__ == "__main__":
    main()
