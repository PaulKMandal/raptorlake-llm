#!/usr/bin/env python3
"""Energy from the processor's own counters (Intel RAPL): whole chip, cores, graphics, platform. Not wall power.

Reading them needs, once after every restart:  sudo chown "$USER" /sys/class/powercap/intel-rapl:*/energy_uj
    bench/power.py [SECONDS]   shows average watts
"""
import bisect, glob, os, sys, threading, time

NAMES = {"package-0": "chip", "core": "cores", "uncore": "graphics", "psys": "platform"}


class Meter:
    """Samples the counters in the background. joules(a, b) and watts(a, b) take times from time.time()."""

    def __init__(self, every=0.25):
        self.every, self.t, self.v, self.zones = every, [], [], {}
        for d in sorted(glob.glob("/sys/class/powercap/intel-rapl:*")):
            try:
                with open(d + "/name") as f:
                    name = NAMES.get(f.read().strip())
                with open(d + "/max_energy_range_uj") as f:
                    top = int(f.read())
                with open(d + "/energy_uj") as f:
                    int(f.read())
            except OSError:
                continue
            if name:
                self.zones[name] = (d + "/energy_uj", top)
        self.total, self.last, self.stop = dict.fromkeys(self.zones, 0.0), {}, threading.Event()

    def sample(self):
        now, raw = time.time(), {}
        for name, (path, _) in self.zones.items():
            with open(path) as f:
                raw[name] = int(f.read())
        self.add(now, raw)

    def add(self, now, raw):
        for name, uj in raw.items():
            step = uj - self.last.get(name, uj)
            if step < 0:  # the counter wrapped around
                step += self.zones[name][1]
            self.total[name] += step / 1e6
        self.last = raw
        self.t.append(now); self.v.append(dict(self.total))

    def run(self):
        while not self.stop.wait(self.every):
            self.sample()

    def __enter__(self):
        if self.zones:
            self.sample()
            self.thread = threading.Thread(target=self.run, daemon=True); self.thread.start()
        return self

    def __exit__(self, *_):
        self.stop.set()
        if self.zones:
            self.thread.join(); self.sample()

    def at(self, when):
        i = min(max(bisect.bisect_left(self.t, when), 1), len(self.t) - 1)
        t0, t1 = self.t[i - 1], self.t[i]
        f = min(max((when - t0) / (t1 - t0), 0), 1) if t1 > t0 else 0
        return {n: self.v[i - 1][n] + f * (self.v[i][n] - self.v[i - 1][n]) for n in self.zones}

    def joules(self, a, b):
        if len(self.t) < 2:
            return None
        x, y = self.at(a), self.at(b)
        return {n: round(y[n] - x[n], 2) for n in self.zones}

    def watts(self, a, b):
        j = self.joules(a, b)
        return j and {n: round(v / (b - a), 2) for n, v in j.items()}


def request(meter, began, ended, timings, idle):
    """Energy of one request, split where llama-server says that reading ended. idle is watts with the model loaded."""
    if not meter.zones:
        return None
    turn = ended - timings["predicted_ms"] / 1000
    start = max(began, turn - timings["prompt_ms"] / 1000)
    read, write, whole = meter.joules(start, turn), meter.joules(turn, ended), meter.joules(began, ended)
    return {"idle_w": idle, "read_j": read, "write_j": write, "whole_j": whole,
            "read_w": meter.watts(start, turn), "write_w": meter.watts(turn, ended),
            "read_j_per_token": round(read["chip"] / max(timings["prompt_n"], 1), 4),
            "write_j_per_token": round(write["chip"] / max(timings["predicted_n"], 1), 4),
            "seconds": round(ended - began, 2)}


if __name__ == "__main__":
    secs = float(sys.argv[1]) if len(sys.argv) > 1 else 5
    with Meter() as m:
        if not m.zones:
            sys.exit("no access to the energy counters; see the top of this file")
        a = time.time(); time.sleep(secs); b = time.time()
    print(m.watts(a, b))
