#!/usr/bin/env python3
"""guard.py note|boot: keeps the final runs going after a freeze of the whole laptop. Changes no test setting.

note (every minute): write which setup, model, test and round is running to ~/llm-work/running.json.
boot (before llm-final starts): if the previous boot ended without a clean shutdown while a setup was
running, count a freeze for it in ~/llm-work/freezes.json and note it in machines/i7-1370p-log.md.
At the second freeze of the same run, write a "failed" result line for it, the way serve.py records
a setup that does not work, so that serve.py goes on with the rest instead of freezing the laptop
again and again.
"""
import json, os, subprocess, sys, time

HOME = os.path.expanduser("~")
REPO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
RUN, FREEZES, SEEN = (os.path.join(HOME, "llm-work", f) for f in ("running.json", "freezes.json", "guard-boot"))
TEXTS = {"short": ["prose-short.txt", "code-short.txt", "chat-short.txt"], "long": ["prose-long.txt", "code-long.txt", "chat-long.txt"]}


def sh(*cmd):
    return subprocess.run(cmd, capture_output=True, text=True).stdout


def serve_args():
    """plan, out, first, rounds of the running bench/serve.py, or None."""
    for pid in sh("pgrep", "-f", "bench/serve.py").split():
        try:
            a = open(f"/proc/{pid}/cmdline").read().split("\0")
        except OSError:
            continue
        i = next((k for k, x in enumerate(a) if x.endswith("bench/serve.py")), None)
        if i is None:
            continue
        opt = lambda k, d=None: a[a.index(k) + 1] if k in a else d
        return {"plan": os.path.join(REPO, "bench/plans", os.path.basename(a[i + 1])), "out": opt("--out"),
                "first": int(opt("--first", 0)), "rounds": int(opt("--rounds", 1))}


def running_name(plan):
    info = sh("podman", "inspect", "-f", "{{json .Config.Cmd}}\t{{json .Config.Env}}\t{{.ImageName}}", "llm-bench-server").strip()
    if not info:
        return None
    cmd, env, image = info.split("\t")
    cmd, env = json.loads(cmd), set(json.loads(env) or [])
    hits = []
    for name, v in json.load(open(plan)).items():
        binary = "/opt/llama/llama-server" if v["build"] == "stock" else f"/w/build/{v['build']}/bin/llama-server"
        if cmd[:1] != [binary] or cmd[1:1 + len(v["args"])] != v["args"] or cmd[1 + len(v["args"]):1 + len(v["args"]) + 1] != ["--host"]:
            continue
        if not {f"{k}={x}" for k, x in v.get("env", {}).items()} <= env:
            continue
        want = v.get("image")  # exact: ":final" is a substring of ":final2" and ":final2-oldmesa"
        if v["build"] == "stock" and (image != want if want else "localhost/webui-local-models" not in image):
            continue
        hits.append((len(v.get("env", {})), name))
    return max(hits)[1] if hits else None  # most env matched: "minus waiting" vs "Full" differ only in env


def finished(out, n):
    p = os.path.join(REPO, "results", out + ".jsonl")
    if not os.path.exists(p):
        return set()
    return {d["name"] for d in map(json.loads, open(p)) if d["round"] == n}


def note():
    s = serve_args()
    name = s and running_name(s["plan"])
    if not name:
        rec = None
    else:
        n = next((n for n in range(s["first"], s["first"] + s["rounds"]) if name not in finished(s["out"], n)), None)
        rec = {"name": name, "out": s["out"], "round": n, "time": time.strftime("%Y-%m-%dT%H:%M:%S%z")}
    with open(RUN + ".tmp", "w") as f:
        json.dump(rec, f); f.flush(); os.fsync(f.fileno())
    os.replace(RUN + ".tmp", RUN)


def log(text):
    with open(os.path.join(REPO, "machines/i7-1370p-log.md"), "a") as f:
        f.write(text + "\n")


def boot():
    bid = open("/proc/sys/kernel/random/boot_id").read().strip()
    if os.path.exists(SEEN) and open(SEEN).read().strip() == bid:
        return  # already looked at in this boot
    open(SEEN, "w").write(bid)
    tail = sh("journalctl", "-b", "-1", "-n", "30", "--no-pager")
    if not tail or "Journal stopped" in tail or "systemd-shutdown" in tail:
        return  # clean shutdown, or no previous boot
    rec = json.load(open(RUN)) if os.path.exists(RUN) else None
    if not rec or rec.get("round") is None:
        log(f"\n## {time.strftime('%Y-%m-%d %H:%M')}: guard: the previous boot ended without a clean shutdown; no setup was running")
        return
    key = f"{rec['name']}|{rec['out']}|{rec['round']}"
    fr = json.load(open(FREEZES)) if os.path.exists(FREEZES) else {}
    fr[key] = fr.get(key, 0) + 1
    json.dump(fr, open(FREEZES, "w"))
    log(f"\n## {time.strftime('%Y-%m-%d %H:%M')}: guard: the laptop froze or lost power during \"{rec['name']}\", {rec['out']}, round {rec['round']} "
        f"(last seen {rec['time']}); freeze {fr[key]} of this run")
    if fr[key] >= 2 and rec["name"] not in finished(rec["out"], rec["round"]):
        kind = "long" if "-long-" in rec["out"] else "short"
        with open(os.path.join(REPO, "results", rec["out"] + ".jsonl"), "a") as f:
            f.write(json.dumps({"name": rec["name"], "round": rec["round"], "text": TEXTS[kind][rec["round"] % 3],
                                "failed": f"the whole laptop froze {fr[key]} times during this run (i915); recorded by machines/guard.py, see machines/i7-1370p-log.md"}) + "\n")
        log(f"- Second freeze: recorded as failed, so serve.py goes on with the other setups.")


if __name__ == "__main__":
    {"note": note, "boot": boot}[sys.argv[1]]()
