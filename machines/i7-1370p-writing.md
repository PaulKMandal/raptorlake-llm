# What limits writing speed on the i7-1370P (ThinkPad T14s Gen 4)?
Task: `machines/WRITING.md`. Measured 2026-12-31 from 22:00, charger in, final runs paused. Raw data in `results/i7-1370p-writing-*`.

## Lead 0: the 14 W power limit
Read only, nothing changed. `results/i7-1370p-writing-limit.csv` logs everything below every 5 s (`machines/limitlog.sh`).
- Two limit registers: the processor's own (MSR, `intel-rapl:0`) allows 55 W long-term; the memory-mapped one (`intel-rapl-mmio:0`) is 14 W long-term (window 128 s), 55 W short-term. The lower one applies, so about 14 W after two minutes of work.
- Not lap mode: `dytc_lapmode` = 0. Platform profile `balanced` (choices low-power, balanced, performance), set by GNOME's Balanced mode through tuned-ppd.
- Not thermald: it exits at boot on this laptop ("dytc_lapmode present: Thermald can't run on this platform").
- Not the charger: the first charger offers 5/9/15/20 V at 3 A (60 W); the driver reported the contract as 5 V, 3 A. At 21:59:35 the owner swapped in another 60 W charger (same offers): the driver then reported 36.1 V, which USB-C does not have, so its voltage reading is unreliable. The limit stayed at 14 W with both chargers (`results/i7-1370p-writing-limit.csv`). The battery is full (100 %, "Not charging"), which ThinkPads report while on the charger.
- The first laptop has the same kind of limit: `intel-rapl-mmio:0` long-term 15 W (`machines/framework-i5-1334u.txt`).
- Most likely source: Lenovo's firmware (DYTC) sets the MMIO long-term limit for the platform profile; 14 W is its value for `balanced`. Not tested, since testing means switching the profile, which changes the limit.

## Memory
- LPDDR5 soldered, 8 channels of 16 bits (128 bits), rated 6400 MT/s, running at 4800 MT/s: at most 76.8 GB/s (`results/i7-1370p-writing-memory.txt`, serial and part numbers left out).
- Processor reading (`bench/membw.c`, fixed, see below), best of 7: 1 thread 26.6 GB/s, 2: 38.1, 4: 42.6, 6: 50.5, 10: 57.1, 14: 57.3 (`results/i7-1370p-writing-membw.txt`). Medians are noisy (thread start and clock ramp inside the timed part).

## Bug found: `bench/membw.c` measured nothing
The result of the read loop went into a `static` array that is never read, so GCC -O3 removed the whole loop (`work()` compiled to `xor eax,eax; ret`) and printed up to 196,818 GB/s. Fixed by declaring the array `volatile`; the loop is back (checked with objdump). **Any membw numbers from the first laptop are invalid and need a rerun with the fixed file.**
