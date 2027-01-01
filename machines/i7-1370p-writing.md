# What limits writing speed on the i7-1370P (ThinkPad T14s Gen 4)?
Task: `machines/WRITING.md`. Measured 2026-12-31 from 22:00 Pacific, charger in, final runs paused, nothing else running. Raw data in `results/i7-1370p-writing-*` and `results/profile-*-write-i7-1370p.txt`. Status: **in progress**; this file is updated after every step.

## What is tested, and why
Writing (one token after another) is the slow part for the owner. On paper the i7 should write much faster than the Framework: twice the memory width (128 instead of 64 bits) and a bigger graphics unit. In the first final runs it wrote only 9 to 20 % faster, and its chip drew 13.9 to 14.0 W while writing, right at a 14 W limit. So the question is which of four things sets the pace:

| Suspect | Why suspected | How it is tested here |
|---|---|---|
| **Power (lead 0)** | Chip at 14.0 W while writing = its long-term limit | Read what sets the limit (lap mode, profile, charger), without changing it. Log graphics clock and throttle flags while writing. Write for about 2.5 minutes: the chip may draw 55 W for the first ~2 minutes (128 s window), then 14 W. If writing slows down after that, power limits it. |
| **Memory** | Writing one token reads all active weights once | Memory type and speed (dmidecode), processor read speed (`bench/membw.c`), and GB/s of every big graphics step (profile: weight size / time). |
| **Graphics code (lead 2)** | Some steps read far slower than others on the Framework | Same profile: compare GB/s between matrix formats and shapes. |
| **Processor side (lead 1)** | On the Framework a token took ~80 ms but its graphics steps only ~65 ms | Time per token without the profiler (3 runs) minus the sum of graphics steps from the profile. |

## Results so far

### Lead 0: the 14 W limit
Read only, nothing changed. `results/i7-1370p-writing-limit.csv` logs it every 5 s (`machines/limitlog.sh`).
- Two limit registers: the processor's own (MSR, `intel-rapl:0`) allows 55 W long-term; the memory-mapped one (`intel-rapl-mmio:0`) is 14 W long-term (window 128 s), 55 W short-term. The lower one applies.
- Not lap mode: `dytc_lapmode` = 0. Platform profile `balanced` (choices low-power, balanced, performance), set by GNOME's Balanced mode through tuned-ppd.
- Not thermald: it exits at boot on this laptop ("dytc_lapmode present: Thermald can't run on this platform").
- Not the charger: the first charger offers 5/9/15/20 V at 3 A (60 W); the driver reported the contract as 5 V, 3 A. At 21:59:35 the owner swapped in another 60 W charger (same offers): the driver then reported 36.1 V, which USB-C does not have, so its voltage reading is unreliable. The limit stayed at 14 W with both chargers. The battery is full (100 %, "Not charging").
- The first laptop has the same kind of limit: `intel-rapl-mmio:0` long-term 15 W (`machines/framework-i5-1334u.txt`).
- Most likely source: Lenovo's firmware (DYTC) sets the MMIO long-term limit for the platform profile; 14 W is its value for `balanced`. Not tested, since testing means switching the profile, which changes the limit.

### Memory
- LPDDR5 soldered, 8 channels of 16 bits (128 bits), rated 6400 MT/s, running at 4800 MT/s: at most 76.8 GB/s (`results/i7-1370p-writing-memory.txt`, serial and part numbers left out).
- Processor reading (`bench/membw.c`, fixed, see below), best of 7: 1 thread 26.6 GB/s, 2: 38.1, 4: 42.6, 6: 50.5, 10: 57.1, 14: 57.3 (`results/i7-1370p-writing-membw.txt`). Medians are noisy (thread start and clock ramp inside the timed part).

### Graphics steps while writing (profile, `bench/opbw.py`)
Build `app` = llama.cpp 5f73971 + `patches/src-app.patch` (identical to `patches/llama-intel-attention.patch`). 8000 bytes of `bench/long.txt`, 64 tokens, `GGML_VK_MAX_IN_FLIGHT=2`, `-ub 512 -fa on`. No cancelled work.
- **lfm25**: 67.2 ms of graphics work per token. Big steps read at 30 to 34 GB/s: output layer q8_0 (278.5 MB) 8.20 ms = 34.0 GB/s; q8_0 11776x2048 32.6; expert up/gate q4_K 30.6; expert up q5_K 34.5.
- **Only about 44 % of the memory's 77 GB/s, and barely more than the Framework's 31 GB/s with half the memory width.** The processor reads 57 GB/s from the same memory, so the memory chips are not what holds the graphics back.
- **Lead 2 reproduced**: the expert down step with the sum fused in (`MOE_DOWN_SUM MUL_MAT_ID_VEC q5_K 2048x1536`) runs at 23.3 GB/s (371 us), while q5_K without the sum (`MUL_MAT_ID_VEC q5_K 1536x2048`) reaches 34.5. So the q5_K format is not slow; the fused sum or the shape is. The q6_K down step: 25.2.
- **New, qwen36-iq4**: its output layer (`MUL_MAT_VEC q6_K 248320x2048`, 417 MB) runs at only 18.7 GB/s, 22.3 ms. It is read in every draft step (26.4 ms in all) and every check step (204.6 ms for 3 tokens, of which 24.1 ms output layer). At 34 GB/s it would take about 12 ms.

### Time per token without the profiler
- **lfm25**, 64 tokens, 3 runs: 78.4, 74.3, 75.2 ms per token (12.8 to 13.5 tokens/s). Graphics steps in the profile: 67.2 ms. **Lead 1 on the i7: about 7 to 11 ms per token outside the graphics steps** (Framework: about 15).
- qwen36-iq4 and the long runs: running.

## Bug found: `bench/membw.c` measured nothing
The result of the read loop went into a `static` array that is never read, so GCC -O3 removed the whole loop (`work()` compiled to `xor eax,eax; ret`) and printed up to 196,818 GB/s. Fixed by declaring the array `volatile`; the loop is back (checked with objdump). **Any membw numbers from the first laptop are invalid and need a rerun with the fixed file.**

## Still to do
- Time per token for qwen36-iq4; long runs of both models with clock, throttle flags and power, to see whether writing slows when the 14 W limit starts.
- Conclusion: memory, graphics code, processor side or power, and the most each lead could gain.
- Then the 540 runs continue (last section of `machines/WRITING.md`).
