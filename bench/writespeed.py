#!/usr/bin/env python3
"""writespeed.py URL TEXT BYTES PREDICT OUT [extra JSON]: time every written token of one reply, without the profiler.

Streams /completion from a running llama-server, notes the arrival time of every token, and samples twice a second the graphics
clock, the graphics throttle flags and the chip's power (bench/power.py). Appends one JSON line to OUT:
  timings of the server, per-token gaps, and the samples. Reads only; changes no setting.
"""
import glob, json, os, sys, threading, time, urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from power import Meter

url, text, nbytes, predict, out = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), sys.argv[5]
extra = json.loads(sys.argv[6]) if len(sys.argv) > 6 else {}
gt = (glob.glob("/sys/class/drm/card*/gt/gt0") or [None])[0]


def read(name):
    try:
        with open(f"{gt}/{name}") as f:
            return int(f.read())
    except (OSError, ValueError, TypeError):
        return None


samples, stop = [], threading.Event()


def watch(meter):
    last = time.time()
    while not stop.wait(0.5):
        now = time.time()
        samples.append({"t": round(now, 3), "mhz": read("rps_act_freq_mhz"), "throttle": read("throttle_reason_status"),
                        "pl1": read("throttle_reason_pl1"), "pl2": read("throttle_reason_pl2"),
                        "thermal": read("throttle_reason_thermal"),
                        "w": meter.watts(last, now) or None})
        last = now


prompt = open(text, errors="replace").read()[:nbytes]
body = {"prompt": prompt, "n_predict": predict, "temperature": 0, "cache_prompt": False, "stream": True, **extra}
req = urllib.request.Request(url.rstrip("/") + "/completion", json.dumps(body).encode(), {"Content-Type": "application/json"})
arrivals, timings = [], None
with Meter() as meter:
    th = threading.Thread(target=watch, args=(meter,), daemon=True); th.start()
    start = time.time()
    with urllib.request.urlopen(req, timeout=3600) as r:
        for line in r:
            line = line.decode().strip()
            if not line.startswith("data: "):
                continue
            d = json.loads(line[6:])
            if d.get("content"):
                arrivals.append(time.time())
            if d.get("stop"):
                timings = d.get("timings")
                break
    stop.set(); th.join()
gaps = [round((b - a) * 1000, 2) for a, b in zip(arrivals, arrivals[1:])]
rec = {"time": time.strftime("%Y-%m-%dT%H:%M:%S"), "bytes": nbytes, "predict": predict, "extra": extra, "start": round(start, 3),
       "first_token_s": round(arrivals[0] - start, 3) if arrivals else None, "timings": timings, "gaps_ms": gaps, "samples": samples}
with open(out, "a") as f:
    f.write(json.dumps(rec) + "\n")
t = timings or {}
print(f"prompt {t.get('prompt_n')} tok at {t.get('prompt_per_second', 0):.1f}/s, wrote {t.get('predicted_n')} at "
      f"{t.get('predicted_per_token_ms', 0):.1f} ms/token ({t.get('predicted_per_second', 0):.2f}/s)")
