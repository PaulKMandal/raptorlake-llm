#!/usr/bin/env python3
"""Measures llama-server on real text, as the app uses it. Speculative decoding only shows its worth here.

    bench/serve.py PLAN.json [--rounds N]

PLAN is {"name": {"build": BUILD or "stock", "args": [...], "image": ..., "env": {...}}}. "stock" is the image of WebUI-Local,
or the one named in "image".
Each round starts every variant once in shuffled order, and asks for prose, code and a quotation of the text.
The hash of every reply is kept: a faster variant with other replies at temperature 0 needs a look at its quality.
"""
import argparse, hashlib, json, os, random, statistics, subprocess, time, urllib.request
import power
from run import cool, env, here

PORT, NAME, HOME = 18080, "llm-bench-server", os.path.expanduser("~")


def call(path, body=None, timeout=5400):
    r = urllib.request.Request(f"http://127.0.0.1:{PORT}{path}", json.dumps(body).encode() if body else None,
                               {"Content-Type": "application/json"})
    return json.load(urllib.request.urlopen(r, timeout=timeout))


def start(v):
    common = ["podman", "run", "-d", "--name", NAME, "--security-opt", "label=disable", "--oom-score-adj", "1000", "--device", "/dev/dri", "--group-add",
              "keep-groups", "-p", f"127.0.0.1:{PORT}:8080", "-v", f"{HOME}/.local/share/webui-local/models:/models:ro",
              *(x for k, val in v.get("env", {}).items() for x in ("-e", f"{k}={val}"))]
    if v["build"] == "stock":
        cmd = [*common, v.get("image", "localhost/webui-local-models"), "/opt/llama/llama-server"]
    else:
        cmd = [*common, "-v", f"{HOME}/llm-work:/w:ro", "localhost/llm-dev", f"/w/build/{v['build']}/bin/llama-server"]
    until = time.time() + 300  # a server stopped in the middle of graphics work keeps its memory until the driver has given up on that work
    while time.time() < until and env().get("avail_mb", 1e9) < 20000:
        time.sleep(3)
    if env().get("avail_mb", 1e9) < 20000:
        raise RuntimeError("less than 20 GB free, not started")
    subprocess.run([*cmd, *v["args"], "--host", "0.0.0.0", "--port", "8080"], check=True, capture_output=True)
    began = time.time()
    while time.time() - began < 600:
        try:
            if call("/health", timeout=3).get("status") == "ok":
                return time.time() - began
        except OSError:
            state = subprocess.run(["podman", "inspect", "-f", "{{.State.Running}}", NAME], capture_output=True, text=True)
            if "true" not in state.stdout:
                break
        time.sleep(1)
    logs = subprocess.run(["podman", "logs", "--tail", "15", NAME], capture_output=True, text=True)
    raise RuntimeError((logs.stdout + logs.stderr)[-1500:])


def cancelled(since):
    """i915 cancels graphics work after 20 seconds without telling the program: replies are garbage and speeds too high."""
    log = subprocess.run(["journalctl", "-k", "--no-pager", "--since", f"@{int(since)}"], capture_output=True, text=True).stdout
    return log.count("Fence expiration") + log.count("GPU HANG")


def hopeless(path):
    """Setups with cancelled work in both of rounds 0 and 1: two different long texts. ABLATION.md, changes after the start."""
    seen = {}
    if os.path.exists(path):
        with open(path) as f:
            for d in map(json.loads, f):
                if d["round"] < 2:
                    seen.setdefault(d["name"], {})[d["round"]] = bool(d.get("cancelled"))
    return {n for n, r in seen.items() if len(r) == 2 and all(r.values())}


PAUSE = HOME + "/llm-work/PAUSE"


def finished(path, n):
    """Setups that already have a result for round n, so that an interrupted final test goes on where it stopped."""
    if not os.path.exists(path):
        return set()
    with open(path) as f:
        return {d["name"] for d in map(json.loads, f) if d["round"] == n}


def wait_if_paused():
    """While the file ~/llm-work/PAUSE exists, no setup is started and no model is in memory (bench/pause.sh)."""
    if os.path.exists(PAUSE):
        subprocess.run(["podman", "rm", "-f", NAME], capture_output=True)
        print("PAUSED", time.ctime(), flush=True)
        while os.path.exists(PAUSE):
            time.sleep(5)
        print("GOES ON", time.ctime(), flush=True)


def main():
    a = argparse.ArgumentParser(); a.add_argument("plan"); a.add_argument("--rounds", type=int, default=3)
    a.add_argument("--asks", default="prose,code,quote", help="which questions to ask")
    a.add_argument("--text", default=here + "/text.txt", help="file to ask about")
    a.add_argument("--idle", type=float, default=10, help="seconds of idle power to measure before each question")
    a.add_argument("--rotate", default="", help="files separated by commas; round 0 asks about the first, round 1 about the second, ...")
    a.add_argument("--first", type=int, default=0, help="number of the first round, to continue an earlier run")
    a.add_argument("--warmup", action="store_true", help="ask one short question first and throw its result away")
    a.add_argument("--fixed", action="store_true", help="replies of exactly 256 tokens")
    a.add_argument("--out", default="", help="name of the result file, if not that of the plan")
    a = a.parse_args()
    if not power.Meter().zones:
        print("NO POWER DATA: run  sudo chown \"$USER\" /sys/class/powercap/intel-rapl:*/energy_uj", flush=True)
    with open(a.plan) as f:
        plan = json.load(f)
    texts = a.rotate.split(",") if a.rotate else [a.text]
    asks = {"prose": "Explain in plain words what the text above is about and what stands out in it.",
            "code": "Write a Python program that parses the settings described above from a file and prints them as a table.",
            "quote": "Repeat the first forty lines of the text above exactly."}
    asks = {k: asks[k] for k in a.asks.split(",")}
    out, seen = os.path.join(here, "../results", (a.out or os.path.basename(a.plan)[:-5]) + ".jsonl"), {}
    skip = hopeless(out) if a.out.startswith("final-long-") and a.first >= 2 else set()
    if skip:
        print("NOT RUN AGAIN, cancelled on both long texts of rounds 0 and 1:", ", ".join(sorted(skip)), flush=True)
        plan = {k: v for k, v in plan.items() if k not in skip}
    for n in range(a.first, a.first + a.rounds):
        with open(texts[n % len(texts)]) as f:
            text = f.read()
        done = finished(out, n) if a.out.startswith(("final-", "final2-", "small-", "31-")) else set()
        order = [k for k in plan if k not in done]; random.shuffle(order)
        for name in order:
            wait_if_paused()
            subprocess.run(["podman", "rm", "-f", NAME], capture_output=True)
            try:
                load = start(plan[name])
                if a.warmup:
                    call("/v1/chat/completions", {"messages": [{"role": "user", "content": "Count from 1 to 20."}], "temperature": 0,
                                                  "max_tokens": 32, "cache_prompt": False})
                for ask, q in asks.items():
                    cool(55)
                    with power.Meter() as rest:  # model loaded, nothing to do
                        time.sleep(a.idle)
                    idle = rest.watts(rest.t[0], rest.t[-1]) if rest.zones else None
                    before, meter = env(), power.Meter()
                    meter.__enter__(); began = time.time()
                    r = call("/v1/chat/completions", {"messages": [{"role": "user", "content": text + "\n\n" + q}], "seed": 1,
                                                      "temperature": 0, "max_tokens": 256, "cache_prompt": False,
                                                      **({"ignore_eos": True} if a.fixed else {})})
                    ended = time.time(); meter.__exit__()
                    t = r["timings"]; m = r["choices"][0]["message"]
                    said = (m.get("reasoning_content") or "") + (m.get("content") or "")
                    lost = cancelled(began)
                    if lost:
                        print(f"INVALID {name}, {ask}: the driver cancelled work {lost} times; reply starts {said[:60]!r}", flush=True)
                    with open(out, "a") as f:
                        f.write(json.dumps({"name": name, "round": n, "ask": ask, "text": os.path.basename(texts[n % len(texts)]), "variant": plan[name], "load_s": round(load, 1),
                                            "timings": t, "reply": hashlib.sha256(said.encode()).hexdigest()[:12],
                                            "said": said, "cancelled": lost, "before": before, "after": env(),
                                            "power": power.request(meter, began, ended, t, idle)}) + "\n")
                    seen.setdefault(("read", name), []).append(t["prompt_per_second"])
                    seen.setdefault(("write " + ask, name), []).append(t["predicted_per_second"])
            except Exception as e:
                print(f"FAIL {name}: {e}", flush=True)
                with open(out, "a") as f:  # a setup that does not work is a result
                    f.write(json.dumps({"name": name, "round": n, "text": os.path.basename(texts[n % len(texts)]), "failed": str(e)[-1500:]}) + "\n")
            log = subprocess.run(["podman", "logs", NAME], capture_output=True, text=True)
            with open(os.path.join(here, "../results", os.path.basename(a.plan)[:-5] + ".log"), "a") as f:
                f.write(f"##### {name}, round {n}\n" + "".join(l + "\n" for l in (log.stdout + log.stderr).splitlines()
                                                              if "drain took" in l or " E " in l or "prompt processing" in l))
    subprocess.run(["podman", "rm", "-f", NAME], capture_output=True)
    for (test, name), v in sorted(seen.items(), key=lambda x: (x[0][0], -statistics.median(x[1]))):
        print(f"{test:14} {name:36} {statistics.median(v):8.2f} tok/s   {min(v):.2f} to {max(v):.2f}  n={len(v)}", flush=True)


if __name__ == "__main__":
    main()
