#!/usr/bin/env python3
"""Statistics of the final tests, as fixed in ABLATION.md: bench/analyse.py RESULT-FILE...

Compares every setup with Full inside the same round (same text, same hour) as a ratio. 95% bootstrap interval over rounds,
paired t test on the logarithms with Holm correction over the main measures of a file, sign-flip permutation test beside it.
A run counts only if no graphics work was cancelled and the reply is sound; the others are listed as failures.
"""
import collections, json, math, random, statistics as S, sys

MEASURES = {"read": ("tok/s", lambda d: d["timings"]["prompt_per_second"]),
            "write": ("tok/s", lambda d: d["timings"]["predicted_per_second"]),
            "total": ("s", lambda d: (d["timings"]["prompt_ms"] + d["timings"]["predicted_ms"]) / 1000),
            "J/token read": ("J", lambda d: d["power"]["read_j_per_token"]),
            "J/token written": ("J", lambda d: d["power"]["write_j_per_token"]),
            "J per request": ("J", lambda d: d["power"]["whole_j"]["chip"])}


REF = "Full"  # or "After: our setup" in the files of the smaller models
MAIN = ("read", "write", "J per request")


def t_test(logs):
    """Two-sided p of a paired t test, by integrating the t density (no scipy here)."""
    n, sd = len(logs), S.stdev(logs)
    if sd == 0:
        return 1.0 if S.mean(logs) == 0 else 0.0
    t, v = abs(S.mean(logs)) / (sd / math.sqrt(n)), n - 1
    # with x = tan(a) * sqrt(v) the tail is an integral of cos(a)^(v-1) from atan(t / sqrt(v)) to pi / 2
    c = math.exp(math.lgamma((v + 1) / 2) - math.lgamma(v / 2)) / math.sqrt(math.pi)
    a, b, k = math.atan(t / math.sqrt(v)), math.pi / 2, 2000
    h = (b - a) / k
    f = lambda x: max(math.cos(x), 0.0) ** (v - 1)
    return min(1.0, 2 * c * h / 3 * (f(a) + f(b) + sum((4 if i % 2 else 2) * f(a + i * h) for i in range(1, k))))


def sound(text):
    """Written before the runs: at least 100 characters, 20 different words, and no word makes up more than 30%."""
    words = text.split()
    return len(text) >= 100 and len(set(words)) >= 20 and collections.Counter(words).most_common(1)[0][1] <= 0.3 * len(words)


def why_not(d):
    if "failed" in d:
        return "did not run"
    if d["cancelled"]:
        return "graphics work cancelled"
    return None if sound(d["said"]) else "reply not sound"


def permutation(logs, rng, n=20000):
    seen = abs(S.mean(logs))
    if len(logs) <= 14:  # all sign patterns
        k = len(logs)
        hits = sum(abs(sum(x if i >> j & 1 else -x for j, x in enumerate(logs)) / k) >= seen - 1e-12 for i in range(2 ** k))
        return hits / 2 ** k
    return (1 + sum(abs(S.mean([x * rng.choice((1, -1)) for x in logs])) >= seen - 1e-12 for _ in range(n))) / (n + 1)


def main(path):
    global REF
    REF = "After: our setup" if "/small-" in "/" + path else "Full"
    rng, runs, bad = random.Random(20261231), collections.defaultdict(dict), collections.defaultdict(collections.Counter)
    for line in open(path):
        d = json.loads(line)
        reason = why_not(d)
        if reason:
            bad[d["name"]][reason] += 1
        else:
            runs[d["name"]][d["round"]] = d
    print("#", path)
    for name, why in bad.items():
        print(f"FAILED {name}: " + ", ".join(f"{k} {v} times" for k, v in why.items()) + f", {len(runs[name])} valid runs")
    out = []
    for m, (unit, get) in MEASURES.items():
        for name, r in runs.items():
            vals = [get(d) for d in r.values() if m[0] != "J" or d.get("power")]
            both = [k for k in r if k in runs[REF] and (m[0] != "J" or (r[k].get("power") and runs[REF][k].get("power")))]
            if not vals:
                continue
            row = {"measure": m, "unit": unit, "name": name, "median": S.median(vals), "n": len(vals)}
            if name != REF and len(both) >= 2:
                logs = [math.log(get(runs[REF][k]) / get(r[k])) for k in both]
                boot = sorted(math.exp(S.mean(rng.choices(logs, k=len(logs)))) for _ in range(5000))
                row.update(ratio=math.exp(S.mean(logs)), low=boot[125], high=boot[4874], p=t_test(logs), perm=permutation(logs, rng), pairs=len(logs))
            out.append(row)
    tested, worst = sorted((r for r in out if "p" in r and r["measure"] in MAIN), key=lambda r: r["p"]), 0
    for i, r in enumerate(tested):
        worst = max(worst, min(1, r["p"] * (len(tested) - i))); r["holm"] = worst
    for m in MEASURES:
        print(f"\n## {m}: {REF} divided by the setup")
        for r in sorted((r for r in out if r["measure"] == m), key=lambda r: -r.get("ratio", 0)):
            more = f"  x{r['ratio']:.3f} ({r['low']:.3f} to {r['high']:.3f})  p={r['p']:.2g}  Holm {r['holm'] if 'holm' in r else float('nan'):.2g}  permutation {r['perm']:.2g}  pairs {r['pairs']}" if "p" in r else ""
            print(f"{r['name']:34} {r['median']:9.3f} {r['unit']:5} n={r['n']}{more}")


if __name__ == "__main__":
    for f in sys.argv[1:]:
        main(f)
