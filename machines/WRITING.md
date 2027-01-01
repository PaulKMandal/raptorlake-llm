# Task for the i7-1370P: what limits writing speed?
Measuring only, requested by the owner. Do not change the setup of the final tests. **Take at most about 2 hours, then continue the 540 runs by yourself** (last section); the owner is asleep. Use only the tuning texts (`bench/text.txt`, `bench/long.txt`), never the held-out texts. Work and push on branch `i7-1370p`.

## Known from the Framework (i5-1334U, one memory channel), lfm25
- Most graphics steps read memory at about 31 GB/s: output layer 278 MB in 9.05 ms, q4_K matrices 32, flash attention 27 at 23,040 cells.
- **Lead 1:** on short chats the graphics steps add up to about 65 ms per token, but a token takes about 80. An estimate from two different kinds of runs. Where do the other 15 ms go: graph building, command recording, submission, waiting, sampling, clock changes?
- **Lead 2:** the expert "down" matrices (`MOE_DOWN_SUM MUL_MAT_ID_VEC` q5_K, 2048x1536, 4 experts, 36 per token) take 423 us each, about 20 GB/s; "up" and "gate" (q4_K) reach 32. The q5_K shader, the shape, or the sum fused into it?

- **Lead 0, power, look at this first:** in the first runs on the i7 the chip drew 13.9 to 14.0 W while writing, in every setup, and its `intel-rapl-mmio:0` long-term limit is 14 W. So writing there runs into the power limit, on a processor meant for 28 W. Why 14 W? ThinkPads lower it in "lap mode" and when the charger is weak or not recognized (`ac` is null in our results). Read, do not change: `/sys/devices/platform/thinkpad_acpi/dytc_lapmode`, `/sys/firmware/acpi/platform_profile`, `/sys/class/power_supply/*/{type,online,status,power_now}`, the limit itself every few seconds over some minutes, on a table and with the charger in. Write down what sets it. Do not change it: the 540 runs go on with the limit as it is.

## Everything goes into this repository
- Every measurement, log, note, script and code change is saved inside the repository and pushed to `i7-1370p` after each step, not only at the end. Raw output: `results/i7-1370p-writing-*`, `results/profile-*-i7-1370p.txt` (`TAG=-write-i7-1370p`). Scripts: `bench/` or `machines/`. Changes to llama.cpp: as a patch in `patches/`.
- Outside the repository are only things that can be made again from it and are too big for it: models, images, source trees and builds in `~/llm-work`. Nothing that exists only there may matter. No notes in `/tmp`, in the home folder or only in the chat.
- At the end: `git status` is clean and `git log origin/i7-1370p..HEAD` is empty. Tell the owner that you checked this.
- The repository is public: no serial numbers (`dmidecode` prints them, leave them out), passwords or tokens.

## Steps, one measurement at a time, charger in, nothing else running
1. Memory type, speed, channels: `sudo dmidecode -t memory` (the owner types the password).
2. Processor memory speed: `gcc -O3 -march=native -pthread bench/membw.c -o ~/llm-work/membw`, then 1, 2, 4, 6, 10, 14 threads.
3. Build the patched llama.cpp as `~/llm-work/build/app`: commit `5f73971935fcf0c8a5fbd422d6423b9213c26948` plus `patches/src-app.patch` (its first lines name the base), options as in `machines/rebuild.sh` but with `-DLLAMA_BUILD_TESTS=ON`, targets `llama-server` and `test-backend-ops`. Copy `bench/long.txt` to `~/llm-work/long.txt`.
4. Profile both models writing 64 tokens after a short text: `BUILD=app BYTES=8000 PREDICT=64 TAG=-write-i7-1370p EXTRA="-e GGML_VK_MAX_IN_FLIGHT=2" bench/profile.sh - lfm2.5/LFM2.5-24B-A2B-UD-Q4_K_XL.gguf 512 on`, the same for `qwen3.6-iq4/Qwen3.6-35B-A3B-UD-IQ4_XS.gguf` with `--spec-type draft-mtp --spec-draft-n-max 2`. Summarize with `bench/opsum.py FILE`. GB/s of the biggest steps from sizes and times.
5. Normal time per written token WITHOUT the profiler, same text and settings, at least 3 times. Its difference to the sum of the graphics steps is lead 1. The profiler itself changes timing.
6. While writing: graphics clock and throttle flags (`/sys/class/drm/card*/gt/gt0/rps_act_freq_mhz`, `throttle_reason_*`) and chip power (`bench/power.py`).
7. Conclude: memory, graphics code, processor side, or power? The most each lead could gain?

Write it to `machines/i7-1370p-writing.md`. If you find a fix, describe it there; it is applied on the first laptop, so that both test the same version.

## Afterwards: continue the 540 runs
1. Everything pushed, no container `llm-bench-server` or `llm-bench-profile` left, power counters readable, limits as before.
2. Merge of `main` brings a `bench/serve.py` that skips setups already measured in a round and can be paused, and drops setups on long prompts after two failures with cancelled work (`ABLATION.md`). So start `machines/run.sh i7-1370p 0` again as the service `llm-final`, as setup.sh prints it; finished runs are not repeated. Check after some minutes that new results with power data arrive, and switch the push timer on again.
3. Log the long-term limit (`intel-rapl-mmio:0/constraint_0_power_limit_uw`) and lap mode once a minute to `results/i7-1370p-limit.csv` during the runs: a limit that changes in between would matter for the analysis.
4. About once an hour: `git fetch origin` and read `git show origin/main:machines/ORDERS.md`. Do not merge while runs are going on.
