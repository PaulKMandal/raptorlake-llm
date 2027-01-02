# Work journal

Bugs and lessons go in `LESSONS.md`: the user wants every one logged there, so update it with each finding.
Bugs in other projects (llama.cpp, Mesa, the kernel) also get a report in `upstream/` that stands by itself, with steps, evidence and what is not proven. Nothing is posted upstream without the user's go-ahead.
LAST STAGE (user, 2026-12-31): once tuning has levelled off, run the leave-one-out tests in `ABLATION.md` and write up the results. The work is not finished, and the heartbeat job must not be deleted, before that.

Goal: the fastest prompt reading and generation for `qwen36-iq4` and `lfm25` on an i5-1334U (2P+8E, AVX-VNNI, UHD graphics, 31 GB).

## State
- 2026-12-30: both models downloaded, WebUI-Local running on port 8082. No benchmark results yet.
- The user approved running `bench/pipeline.sh` and all further tests in chat (2026-12-30, "Why are you asking me approval?"). Do not ask again for tests.

## Queue
1. Baseline: stock WebUI-Local settings, prompt reading and generation, both models.
2. CPU only against Vulkan against a split; thread counts and P/E core pinning.
3. Compiler: native build, newer GCC, Clang, LTO, against the portable build.
4. Batch sizes, flash attention, KV cache types, mmap/mlock/huge pages.
5. Speculative decoding: MTP depth, n-gram drafts.
6. Newer llama.cpp and Mesa; Intel's own backends (SYCL, OpenVINO).
7. Kernel-level changes in llama.cpp, guided by profiles.
8. Power profile and thermals.

## Rules
- Never pause or stop because of battery or power (user, 2026-12-30). Record the power state with each result and carry on.
- Commit and push constantly (user, 2026-12-30). `dev/autosave.sh` runs every 5 minutes; also run it after each result.

## Existing work for this chip
- In our pinned llama.cpp already: AVX-VNNI Q4_K repack (ggml-org #33343, author reports +36% reading on an i7-13700). Helps `lfm25`, whose experts are mostly Q4_K. No x86 repack kernels for Q5_K, IQ3_S or IQ4_XS.
- ggml-org #30991 (open): AVX-VNNI tiled matmul for all K and IQ formats, about +25% reading on an i9-12900K. Build `vnni`.
- unslothai #470 (open, AGPL): several rows at once per expert, for speculative decoding on MoE. Build `mmid`. Tested locally only; do not copy it into this repo or WebUI-Local without a licence decision by the user.
- Our own idea: x86 repack kernels for IQ3_S, IQ4_XS and Q5_K, the formats without one.

## Findings from reading the code (not measured yet)
- Expert matmul (`MUL_MAT_ID`) gives every thread an equal, fixed share when an expert has one row, which is the case when writing. With 2 fast and 8 slow cores the fast ones wait. `patches/src-hybrid.patch` hands out 32-row chunks dynamically instead; `GGML_MMID_DYN=0` switches it off, so one binary can be compared with itself. Compiles; not yet built in full, tested for correctness or timed.
- The repacked expert path (`repack.cpp`, `forward_mul_mat_id`) also uses equal shares, and only ever calls the one-row GEMV, even with many rows. So the AVX-VNNI Q4_K GEMM (#33343) does NOT reach the experts of `lfm25`, contrary to the note above.
- To test, once benchmarks are allowed:
  1. `src-hybrid` with GGML_MMID_DYN=0 and 1, both models, writing speed.
  2. `lfm25` with `--no-repack`, which lets the tiled code with #30991 handle its experts: reading speed.
  3. If 2 helps: GEMM and dynamic shares in the repacked expert path.

## 2026-12-30 19:05
- The first benchmark queue (started before the block) is running: baseline and threads for both models. Leave it alone.
- `lfm25` does not load with WebUI-Local's graphics settings (32K context, `-ub 512 -fa off`): Vulkan cannot allocate a 2.1 GB compute buffer. To test when the queue is done: `-fa on`, `-ub 256` or `128`, fewer layers on the GPU, CPU only.
- Baseline `lfm25` on the CPU, stock image, 10 threads: reads 48.6, writes 6.6 to 6.9 tokens a second.
- `src-hybrid` now shares work dynamically in the repacked expert path too. NOT compiled since that change.

## 2026-12-30, thread results for `lfm25` (2 rounds, spread under 6%)
- CPU, reading 256: 12 threads 68.9, 10 threads 57.2, 6 threads 41.1. Writing 32: 6 threads 16.0, 2 threads 15.1, 10 threads 7.3, 12 threads 7.8.
- Graphics, small context: reading 108.5, writing 15.3.
- So on the CPU: 6 threads for writing, 12 for reading (`-t 6 -tb 12`).
- `qwen36-iq4` failed to start with the stock graphics settings as well, both rounds. Fix loading in WebUI-Local first when the queue is done.

## 2026-12-30 19:25
- Baseline `qwen36-iq4` on the CPU, stock image, 10 threads, with its draft model: reads 27.6, writes 7.4 to 7.8. Its thread test is running, then `bench/pipeline.sh` (builds and patch comparison).
- `qwen36-iq4` on graphics fails while loading the weights (1.07 GB allocation), `lfm25` later at the compute buffer. The app assumes 22 GB for graphics (75% of RAM x 0.88); check the real Vulkan heap size, then correct `gpu_gb()` in `server/models.py`.

## 2026-12-30, first queue finished
- `qwen36-iq4`, no draft model, 2 rounds. CPU reading: 12 threads 39.8, 10 threads 35.7. CPU writing: 2 threads 7.55, 6 threads 7.36, 10 threads 4.49. Graphics, small context: reading 85.0, writing 7.60.
- Why neither model loads in the app: its Mesa 25.0.7 offers 15.5 GiB for graphics, Mesa 26.1.6 (trixie-backports) 23.3 GiB. Same chip, same image otherwise. Containerfile changed on `raptorlake-tuning`; image not yet rebuilt, loading not yet tested.
- Next, after `bench/pipeline.sh`: build the image under a test tag, load both models at 32K context on graphics, then compare `-fa on/off`, `-ub`, draft depth.
- Then the CPU: `qwen36-iq4` with its draft model at `-t 2` and `-t 6`, `-tb 12`.

## 2026-12-30 19:45, patch comparison, `lfm25`, FIRST ROUND ONLY (of 3), tokens a second
- Dynamic sharing (`hybrid`), same binary off / on: writing at 10 threads 8.52 / 15.62, at 6 threads 16.04 / 17.09; reading at 12 threads 68.9 / 75.2. So equal shares were most of the loss at 10 threads.
- #30991 (`vnni`), reading at 12 threads: 75.2 against 69.1; with `--repack 0` 93.3, while `--repack 0` alone gives 69.0. As expected, the tiled code only reaches the Q4_K experts without repacking.
- `mmid`: no change without speculative decoding, as expected. `clang-pin` writes at 3.9 with 6 threads: check whether that repeats.
- `src-best` = `vnni` + `hybrid`, prepared, not built. When `bench/pipeline.sh` is done: build it, check that replies at temperature 0 match with the patches on and off, then time it with `--repack 0` and 1.

## 2026-12-30 20:05, `lfm25` patch comparison complete (3 rounds, medians)
- Reading, 12 threads: base 69.0; dynamic sharing 75.2; #30991 75.4; #30991 with `--repack 0` 93.2.
- Writing, 6 threads: base 16.0; dynamic sharing 17.1; `--repack 0` alone 17.1. At 10 threads: sharing off 7.8, on 15.6. Clang once gave 3.9, then 17.3 and 17.4: an outlier.
- `qwen36-iq4`, nearly complete: writing at 6 threads 7.4 without sharing, 8.5 with it; reading at 12 threads 38.5 base, 47.2 with #30991.
- Queued: `bench/stage2.sh` (build `src-best`, app image with newer Mesa as `:mesa26`, plans `04-real-*`). Compare the `said` field of "cpu best" with "cpu best, sharing off" to check that replies are the same.

## 2026-12-30 20:25
- `qwen36-iq4` patch comparison complete (3 rounds): reading at 12 threads base 38.5, #30991 47.2; writing at 6 threads base 7.4, dynamic sharing 8.5. `mmid` no change without drafts. Clang reads slower (29.3).
- `bench/stage2.sh` is running. `lfm25`, real text (2200 tokens in, 256 out), ONE round, tokens a second, reading / writing:
  - graphics with Mesa 26.1, 32K context: loads. `-fa on` 111 / 11.2, `-fa off` 103 / 10.9 (one question so far).
  - CPU, `src-best`, `-t 6 -tb 12 --no-repack`: 68.5 / 13.0. With repacking 56.3 / 13.0. Stock app on the CPU was 48.6 / 6.7.
  - Dynamic sharing on or off: same replies, all three questions. But NO gain here (13.04 / 13.03 writing, 68.5 / 69.9 reading). The short test's +7% does not carry over to `lfm25` with `--no-repack`; #30991 and the thread counts do the work.
- To test after stage 2: why short and long runs differ (context depth, heat, core placement); pinning (`-C`, `--cpu-strict`), `--poll`, `--prio`; `-fa on` as the app's default on Intel; smaller `-ub`; Q8_0 for `lfm25`'s token embedding is irrelevant.

## 2026-12-30 20:35
- `lfm25` on graphics, all three questions: `-fa off` reads 113.9 and writes 10.95, `-fa on` 111.5 and 11.24. A wash; the earlier note that `-fa off` is slower rested on one question.
- Queued after stage 2: `bench/stage3.sh`, thread placement and "read on graphics, write on the CPU" (`-ngl 0` with Vulkan: batches of 32 or more tokens are sent there, weights are copied each time, hence `-ub 2048`; needs `--no-repack`).

## 2026-12-30 21:05, `qwen36-iq4`, real text, one round of three questions, medians, reading / writing
- Graphics (Mesa 26.1, loads at 32K): app settings 83.4 / 5.62; `-fa on` 77.0 / 6.46; `-fa on` with 2 drafts 75.8 / 7.63 (best all round); `-fa on` without drafts 79.0 / 6.12.
- CPU, `src-best`, 6 and 12 threads: 1 draft 34.6 / 7.76, none 36.6 / 6.76. Stock app on the CPU at 10 threads: 27.6 / 7.4 to 7.8.
- Dynamic sharing on or off: same replies to all three questions, and NO gain on real text (7.76 / 7.79 writing), as with `lfm25`. The gains in `03-patches` (+14%, +7%) were from 32-token runs. Not worth proposing for the app unless stage 3 shows a gain with 10 pinned threads.
- Queued: `bench/stage4.sh`, graphics with 2 to 4 drafts, `-ub` 256 to 1024, both models. `bench/show.py PLAN` prints any plan.

## 2026-12-30 21:25, placement, `lfm25`, real text, FIRST ROUND, reading / writing
- Pinning: no pinning 68.6 / 13.00; 2 fast + 4 slow 69.8 / 13.16; all 10 cores 69.8 / 13.15 (sharing on); fast cores only 69.7 / 11.44. Waiting style (`--poll`): no effect.
- Writing on the CPU levels off at 13 whatever the threads do, which points to memory speed as the limit. More CPU work on writing is unlikely to pay.
- Reading on graphics, writing on the CPU: 116 / 11.6 with `-ub 2048`, 76.5 / 11.6 with 512. Loses the CPU's writing speed and does not beat plain graphics. Drop it unless `qwen36-iq4` differs.
- Plain graphics with `-ub 1024`: 134.8 / 11.6, against about 112 / 11.2 with 512. The app uses 512 on Intel. `06-gpu-*` now tests 1024 and 2048 instead of 256.

## 2026-12-30 22:45
- `qwen36-iq4` on graphics, reading / writing: `-fa on`, 2 drafts, `-ub 2048` 99.1 / 7.57 (2 rounds) WINNER; `-ub 1024` 91.9 / 7.41; `-ub 512` 75.9 / 7.55; `-fa off` 81.9 / 6.61; 3 drafts 75.8 / 6.28; 4 drafts 75.9 / 5.81.
- Mixed "read on graphics, write on the CPU", pinning, `--poll`: dropped for both models.
- On `raptorlake-tuning`: settings of a model now override the general ones, and `qwen36-iq4` has the winner. `lfm25` follows when `06-gpu-lfm25` is done.
- Queued: `bench/stage5.sh`, a prompt of nearly 32K. If `-ub 2048` fails there, use 1024. Then rebuild the image, start the app from the branch and chat with both models.

## 2026-12-30, `06-gpu-lfm25` finished (2 rounds, three questions, medians, reading / writing)
- `-fa on`: `-ub 2048` 167.8 / 11.63 WINNER, 1024 150.7 / 11.30, 512 116.9 / 11.22. `-fa off -ub 512` (app) 117.4 / 10.91. On `raptorlake-tuning` now.
- Left: `bench/stage5.sh` (long prompt, running), then rebuild the image and check the app from start to finish.

## 2026-12-30 23:50, IMPORTANT: large batches can corrupt replies on this graphics chip
- `qwen36-iq4` with `-ub 2048` and 24,003 tokens wrote only "#!#!#!". With `-ub 512` the reply was sensible.
- Matches llama.cpp #32370: i915 cancels graphics work that runs over 20 seconds, says nothing to the program, and only logs "Fence expiration time out". Skipped work also makes reading look faster than it is.
- `-ub 2048` is off the branch for both models. Any graphics result counts only if the kernel log shows no "Fence expiration" during the run.
- Checked every graphics run against the kernel log: all runs with about 2,200 tokens are clean, so those speeds stand. The long prompt had cancelled work with `-ub 2048` (50 messages) AND `-ub 512` (80 messages, although its reply looked fine). So WebUI-Local's own settings are unsafe with long prompts too.
- Queued: `bench/stage6.sh`, long prompts with `GGML_VK_DISABLE_ASYNC=1`. `bench/serve.py` now prints INVALID and stores `cancelled` when the driver drops work.
- Other ways out, both need the user: boot option `i915.request_timeout_ms=0`, or the `xe` driver. A kernel fix is under review upstream.

## 2026-12-31 00:10
- `lfm25`, 24,022 tokens: `-ub 512` clean (0 cancelled), reads 66.6, writes 9.33. `-ub 2048` 22 cancelled, reply only blank lines.
- `src-drain` (from the version the app uses): `GGML_VK_DRAIN_SUBMITS=N` lets the queue empty after every N submissions within a graph. Queued as `bench/stage7.sh` with N=4 and `-ub 2048`. If replies are right and nothing is cancelled, it can go into the app as a patch in `patches/`.

## 2026-12-31 00:15
- The user wants the graphics patch (`src-drain`) built first, for the speed of large batches. Order now: `bench/stage7.sh`, then `bench/stage6.sh`.
- `GGML_VK_DISABLE_ASYNC=1`, `qwen36-iq4`, 24,003 tokens, `-fa off -ub 512`: nothing cancelled, reads 52.1, writes 2.65 (slow: without flash attention, writing suffers at depth).

## 2026-12-31 00:30, the graphics patch works for `lfm25` (one run each)
- `src-drain`, `GGML_VK_DRAIN_SUBMITS=4 GGML_VK_DISABLE_ASYNC=1 -fa on -ub 2048`. 24,022 tokens: nothing cancelled, sensible reply (same opening as with `-ub 512`), reads 84.5, writes 9.08. Without the patch: `-ub 2048` blank lines, `-ub 512` correct at 66.6 / 9.33.
- 2,177 tokens, "prose" question: 150.3 / 11.43. Unpatched, the same question read at about 155, so the waiting costs a few percent.
- `qwen36-iq4` is next in the same job. If it passes: patch into `patches/`, `server/Containerfile` and `ENV` on `raptorlake-tuning`, both models to `-ub 2048`, rebuild, test the app.

## 2026-12-31 00:50, the graphics patch FAILS for `qwen36-iq4` with N=4, `-ub 2048`
- 24,003 tokens: 35 cancelled, reply "3333...", reads 29.2. The short prompt was fine (75.0 / 6.18, nothing cancelled).
- Guess: submissions are cut by estimated work, and the estimate may miss some of this model's operations, so 4 pieces can still take too long.
- Running: `bench/stage6.sh` (`GGML_VK_DISABLE_ASYNC=1` alone). Queued: `bench/stage8.sh`, N=1 with `-ub` 512, 1024, 2048.
- Secure Boot lockdown ("integrity") rules out changing request_timeout_ms at run time; only the boot option is left, and the user was advised to leave it for now.

## 2026-12-31 00:55, why the graphics patch fails for `qwen36-iq4`
- The work estimate gives 0 for everything but matrix products, convolutions and flash attention, so for the gated delta net and SSM operations too (3 of 4 layers).
- In the failed run nothing was cancelled for the first 240 s (about 8K tokens), then in groups 20 s apart to the end: something grows with the context.
- Queued after stage 8: `bench/profile.sh` with `-ub 2048`, flash attention on and off, to see which operation it is. Then split that one, or cut pieces by measured time.
- The user wants `-ub 2048` to work for `qwen36-iq4` as well (2026-12-31). Order now: profile, fix, stage 8 (N=1), and small batches (stage 6) last, as the fallback.
- Profile of `qwen36-iq4`, first 2,048 tokens on graphics: 22.5 s in all, no single operation over 0.31 s (flash attention, which grows with the context: about 4 s by 24K). So no step is slow enough to be cancelled; something stalls. The patch now logs waits (`GGML_VK_DRAIN_LOG=MS`) with the operations concerned; plan `11-stall-qwen36-iq4`.

## 2026-12-31 01:05, FOUND: flash attention
- `qwen36-iq4`, `-ub 2048`, waiting after every piece: single `FLASH_ATTN_EXT` operations take 0.31 s at 2K tokens of context and 8 to 14 s at 22K to 24K. Context grew 11 times, time about 37 times. There are 11 per batch, so late in a long prompt they are nearly all of the time. Two of them waiting together pass 20 s, which is why N=4 failed.
- With N=1 nothing was cancelled in 22K tokens, so 2048 can be correct; the reply is still to be checked. It reads only 27 tokens a second there.
- Next: plan `12-attention-qwen36-iq4` (attention without flash, and the shader's "flip" switch). Then, if useful: flash attention for writing only, or a fix in the shader for long contexts.

## 2026-12-31 01:10, the strictest setting also FAILS; go after the cause
- `11-stall` finished: 24,003 tokens, reads 24.2, writes 4.64, 2 cancelled, reply starts with a stray `#!`. A single flash attention operation took 19.9 s at 24K, so waiting after every piece cannot be enough.
- The user asked for the cause to be found and fixed, not worked around. Dropped plan `12-attention`: the "flip" switch only exists on the coopmat path, and this chip has no coopmat, so those two runs would have measured nothing.
- Not throttling: 1250 MHz, no throttle reasons, 69 C.
- This chip uses the scalar shader, with `block_rows` limited to 8 on Intel: every 8 rows of each head read all of K and V again. Idea to test: beyond the 12 MB cache each of those passes comes from memory. Next: measure that one operation with test-backend-ops at several context sizes and block sizes.

## 2026-12-31, attention step alone (`bench/attn.sh`, batch 2,048)
- K/V 2048 / 4096 / 8192 / 16384: 0.44 / 1.12 / 2.21 / 4.36 s, about 125 GFLOPS from 4K on. So it scales linearly; the "reads fall out of cache" idea does not explain the slowdown. Larger blocks do not clearly help (rows,split,cols at 8K: 16,8,32 2.07 s; 16,16,32 3.74; 8,8,64 3.22; 32,16,32 3.35).
- In the server the same step took about 7.6 s at 16K and 19.9 s at 24K. Something differs there: clock (one sample said 500 MHz, later ones 1250), memory pressure (4.3 GB of swap in use), or the test's mask letting blocks be skipped.
- Next: `bench/sustain.sh`, which logs clock and temperature beside the step time over a long run; then a causal mask in the test.
- Correction from `results/11-stall-qwen36-iq4.log`: in the server one attention step also grows about linearly, 2.0 s at 6K to 9.7 s at 20K. Only the last batch (24K) jumped, to 12 to 20 s per step. So there are two things: the step is slow at every length, and something made the last batch up to twice as slow.
- Slow at every length: 70 to 125 GFLOPS, while plain matrix products reach about 1,000 on the same chip (profile above). That gap is the thing to fix. Attention without flash uses matrix products: plan `12-attention` now holds only `-fa off -ub 2048`.
- The step alone at 16K now takes 6.3 to 6.9 s (4.36 earlier) at the same 1250 MHz, so speed varies between runs; unexplained.
- `sustain.sh` 300 s at 16K: steady at 4.3 to 4.5 s, 1250 MHz, 70 C, power limit touched only twice. The first minute took 6.0 to 6.9 s at the same clock. So no throttling; the slow spells look like something else competing (memory or CPU), not confirmed. The server's 7.6 s at 16K is still 1.7 times slower than the step alone.
- Running: plan `12-attention` (`-fa off -ub 2048`).
- DECISION (user): fix flash attention itself; `-fa off` is only a yardstick, not the solution. Next after plan `12`: compiler statistics for the attention shader (spills, SIMD width, instruction count), then fix the scalar shader or its Intel tuning, checked with `bench/attn.sh` and test-backend-ops correctness.

## 2026-12-31 01:25, yardstick and the first cause
- `12-attention` (`-fa off -ub 2048`, N=1), 24,003 tokens: reads 59.5, writes 2.34, nothing cancelled, sensible reply. The fixed flash attention has to beat this.
- Compiler statistics of the attention shader (`GGML_VK_PIPELINE_STATS=flash_attn`): only 8 lanes wide, 24 spills and 87 fills, 477 memory messages. So the compiler runs out of registers. The Intel rule `row_split = block_rows` ("one row per thread", chosen on Arc A770) also makes every loaded K and V value serve one row only. Trying smaller splits.
- Tiles at 4,096 tokens (rows,split,cols: seconds, spills/fills): 8,8,32 (today's rule) 1.12, 1.48, 1.64, 24/87; 8,4,32 0.94, 0.87, 293/521; 8,4,16 1.03, 252/450; 16,8,16 0.93, 270/489; 8,8,16 1.09, 0/0; 8,2,32 5.06; 16,4,32 6.03.
- So `row_split` 4 helps (about 1.3 to 1.9 times) in spite of spilling. Running: llama.cpp's own attention tests with 8,4,32, then plan `13-tile` on the long prompt. Next: restructure the shader so that it shares loads without spilling.
- Queued after `13-tile`: `bench/tiles.sh` with narrow blocks. Idea: a thread holds 8 columns of K and V loads at once, which is what overflows the registers. With 1 or 2 columns per thread the loads can still be shared between rows, without spilling.
- Keep the image `localhost/webui-local-models:latest` (as shipped) until the tests in `ABLATION.md` are done: when rebuilding the app, tag it first as `:original`.

## 2026-12-31 01:45, `-ub 2048` with flash attention is correct for `qwen36-iq4` (one run)
- `13-tile` (8,4,32, N=1, no async), 24,003 tokens: reads 36.2 (24.2 before), writes 4.58, nothing cancelled, sensible reply, longest wait 7.8 s (19.9 before).
- llama.cpp's own attention tests with this tile: 3135 of 3135 pass (f16 K/V).
- Target stays 59.5 (reading without flash attention). Running: `tiles.sh` with narrow blocks, then the shader itself.
- `tiles.sh` at 4,096: narrow blocks are worse (8,4,8 1.5 to 1.8 s; 8,4,4 2.5 to 2.9; 16,8,8 1.3; more than one or two rows per thread 6.5 to 7.8) and still spill with one column, so the K/V loads are not what overflows. 8,4,32 confirmed: 0.82, 0.86 against 1.38, 1.21 built in.
- Next: shared-memory staging of K and V (used for Honeykrisp and NVIDIA), with larger workgroups: `GGML_VK_FA_TILE=ROWS,SPLIT,COLS,STAGING,WORKGROUP`. If the scalar shader stays below matrix speed: do large batches inside the flash attention operation with the matrix shaders, in bounded pieces, and keep the scalar shader for writing.
- Staging K and V in shared memory is slower too (1.07 to 2.28 s against 0.81 for 8,4,32), so block shapes are exhausted. Now: matrix shaders inside `FLASH_ATTN_EXT` for large batches on Intel without coopmat (K x Q, softmax, V x P, in pieces of bounded size); scalar shader stays for small batches.
- Written: `ggml_vk_flash_attn_matmul` in `src-drain` (on by default for Intel without coopmat, 64 or more queries, f16 K/V; `GGML_VK_DISABLE_FA_MATMUL=1` turns it off, `GGML_VK_FA_MATMUL_MB` sets the memory for scores, 256 by default), with 25 new correctness cases. Being built and tested; then the long prompt.

## 2026-12-31, flash attention out of the matrix shaders: 5 times faster (step alone, one run each)
- Batch 2,048, K/V 4,096: 0.217 s (634 GFLOPS) against 1.14 with the old path and 0.81 with the best tile. K/V 16,384: 0.889 against 4.27. With 64 MB for scores instead of 256: 0.216 and 1.31, so keep 256.
- New correctness cases: 25 of 25 pass. Running: all f16 attention tests, then plan `14-matmul` on the long and short texts for both models.
- The user wants power tracked in the final tests (see `ABLATION.md`). The energy counters need read access from the user; not given yet. Write the sampler and check it before the freeze.

## 2026-12-31 02:15, the server did not use the new path
- `14-matmul` stopped: same speed as before. llama-server passes a list of K/V rows with flash attention (`ggml_flash_attn_ext_rows`), and the new path only took plain K/V. The single-step test had no list either; reading through the list inside the shader may be why the step was always about 1.7 times slower in the server.
- The new path now gathers the listed rows first (existing `fa_kv_rows_copy` shader). 18 correctness cases and 3 timings with row lists added; `GGML_VK_FA_MATMUL_LOG=1` says why the path is skipped. Checking with `~/llm-work/check-fa.sh`.
- Energy counters are readable (the user ran the command; until the next restart). While reading a prompt: chip 10.3 W, cores 2.2, graphics 5.9, psys 15.8.

## 2026-12-31 02:15, power is logged in every server test
- `bench/power.py` (energy counters) is built into `bench/serve.py`: joules and watts for reading and writing, joules per token, idle watts for 10 s before each question. `bench/show.py` prints them. Results from before this have no power data; the out-of-the-box setups will be measured again in the final tests, with power.
- 42 of 42 correctness checks pass for the matmul path with row lists. The single-step timings with row lists are NOT valid: the tool puts many repeats into one job and the driver cancelled 68 pieces. Judge by the server runs.
- To measure: where the matmul path starts to pay. The limit of 64 queries is a guess. Try 1, 4, 8, 16, 32, 64, 128 queries at several context lengths, with row lists, one operation per job (question from the user: why not use it for everything?).

## 2026-12-31 02:20, TARGET BEATEN: the new flash attention in the server (one run)
- `14-matmul`, `qwen36-iq4`, `-ub 2048 -fa on`, N=4, 24,003 tokens: reads **63.0**, writes **4.86**, nothing cancelled, sensible reply. Old flash attention 24.2 / 4.64 (N=1, 2 cancelled); flash attention off 59.5 / 2.34 (N=1).
- Power: 15.3 W while reading, 15.1 W while writing (graphics 9.4 and 9.0), idle 1.25 W. 0.243 J per token read, 3.10 J per token written, 6,622 J for the request. The chip is at its 15 W limit, so fewer joules per token now also means more speed.
- Source prepared, NOT built yet (benchmark running): `GGML_VK_FA_MATMUL_MIN` (default 64) and timing cases with row lists for 1 to 2,048 queries at 2K, 8K and 24K; `op_flops` added so that the tool repeats less and stays under 20 s. After `14-matmul`: `~/llm-work/check-fa.sh`-style build, then time each batch size with MIN=1 against MIN=100000.
- App integration, next: a clean patch without the experiments (no `GGML_VK_FA_TILE`, no logging) as `patches/llama-*.patch` in WebUI-Local, applied in `server/Containerfile`; `GGML_VK_DISABLE_ASYNC=1 GGML_VK_DRAIN_SUBMITS=4` only for Intel graphics, from `server/models.py`; `-ub 2048`. Then rebuild (the original image is kept as `:original`) and chat with both models.

## 2026-12-31 02:40, `14-matmul` complete (one run each, nothing cancelled, all replies sensible)
| Model, tokens in, waiting | read | write | J per token read / written |
|---|---|---|---|
| qwen36-iq4, 24,003, N=4 | 63.0 | 4.86 | 0.243 / 3.10 |
| qwen36-iq4, 24,003, N=1 | 62.9 | 4.46 | 0.243 / 3.32 |
| qwen36-iq4, 2,184, N=4 | 78.7 | 6.25 | 0.233 / 2.47 |
| qwen36-iq4, 2,184, N=1 | 76.2 | 5.63 | 0.233 / 2.64 |
| lfm25, 24,022, N=4 | 95.3 | 9.16 | 0.164 / 1.65 |
| lfm25, 2,177, N=4 | 142.5 | 11.61 | 0.150 / 1.46 |
- lfm25 long: 95.3 against 84.5 with the old attention and the same waiting.
- Short prompts are slower than without waiting (same question: qwen about 85, lfm25 about 155). Running: `results/switchover.txt`. Then `15-waits`: how much waiting is needed (short text, 2 rounds), to win that back.

## 2026-12-31 03:00, switch-over point (`results/switchover.txt`, one attention step with row lists, nothing cancelled)
- ms, new/old code. 24K context: 1 query 52.9/4.7, 3: 52.9/12.3, 8: 52.9/32.0, 16: 37.7/105, 64: 66.9/440, 512: 640/3390. Same picture at 2K and 8K.
- So the old code wins up to 8 queries and the new one from 16 on, by 3 times at once. The old code also loses its grouped mode above 8. Default changed from 64 to 9 in the source (not built yet; check 9 and 12, and the new correctness cases).
- Writing stays on the old code. At 24K with 3 queries it costs 11 x 12 ms = 135 ms per step: a target for later.

## 2026-12-31 02:50, clean patch for the app
- `~/llm-work/src-app` (pinned llama.cpp + `patches/src-app.patch`, 193 added lines): waiting after submissions and the matmul path of flash attention, without the tile experiment and logging. NOT compiled or tested yet; build after `15-waits` finishes.
- Next, in order: read `15-waits` and choose N; build `src-drain` (switch-over at 9, new cases) and `src-app`; run all f16 attention tests on both; check 9 and 12 queries; then the WebUI-Local branch (patch, Containerfile, Intel-only variables, `-ub 2048`), image, chat with both models.

## 2026-12-31 03:05, `15-waits`, qwen36-iq4 done (2,184 tokens, 2 runs each, all replies the same)
| waiting | read | write |
|---|---|---|
| none | 84.3 | 6.59 |
| async off | 82.3 | 6.43 |
| N=12 | 79.8 | 6.44 |
| N=8 | 79.5 | 6.75 |
| N=4 | 78.3 | 6.28 |
- Waiting costs at most 7% when reading. Writing differs by up to 7% without a clear order, so two runs do not settle it.
- Next: build and test `src-app`, then `16-waits-long` (24,000 tokens, build `app`): which of async off, N=8, N=12 is safe on long prompts.

## 2026-12-31 03:28
- `15-waits`, lfm25 (2,177 tokens, 2 runs, all replies the same): none 147.1 / 12.14, async off 146.7 / 12.08, N=12 144.8 / 12.07, N=8 144.0 / 11.99, N=4 142.0 / 11.59.
- `src-app` compiles; `bench/stage9.sh` is checking all f16 attention cases, then long prompts.
- WebUI-Local branch prepared, NOT built or run: `patches/llama-intel-attention.patch`, applied in `server/Containerfile`; waiting variables for Intel graphics only (`DRAIN_SUBMITS`, provisional 8, to be set from `16-waits-long`); `-ub 2048` for the two models. Build the image only when no benchmark runs.

## 2026-12-31 03:46, N=8 IS NOT SAFE for qwen36-iq4
- `src-app`: 3749 of 3749 f16 attention tests pass, nothing cancelled. Switch-over at 9 confirmed: 24K context, 8 queries 51.7 new / 33.7 old ms, 9 queries 35.9 / 105.4.
- `16-waits-long`, qwen36-iq4, 24,000 tokens: N=8 cancelled 2 times and async off 60 times, both reply `3333`. App branch set back to N=4. N=12 and lfm25 still running.
- A fixed count is fragile: the time of a submission depends on model, batch and context. Next: let the patch decide from measured time.
- Margin of the fixed count N=4 at 24,000 tokens: longest wait 12.3 s (qwen36-iq4), 15.6 s (lfm25) of the 20 s allowed. Too thin for the full 32K context.
- New in `src-app` (not built yet): `GGML_VK_MAX_IN_FLIGHT=N`, at most N unfinished submissions, one fence each. With 2 the graphics chip always has the next piece ready, and the longest wait is two pieces (one piece took at most 3.7 s for qwen). Replaces `GGML_VK_DRAIN_SUBMITS` there. To do after stage9: build, all f16 attention tests, `17-flight` on long and short text; then use it in the app branch, whose variable and patch still are the old ones.

## 2026-12-31 04:05
- `16-waits-long`: N=12 is not safe either (qwen36-iq4 14 cancelled, lfm25 20), nor async off alone for lfm25 (20). Replies are garbage, so the speeds of this plan are void. lfm25 with N=8 is running, then `bench/stage10.sh` (build, tests, `17-flight`) starts by itself.

## 2026-12-31 04:28
- lfm25, 24,000 tokens, N=8: 6 cancelled, garbage. Only N=4 or less was ever clean.
- `GGML_VK_MAX_IN_FLIGHT`: 3749 of 3749 f16 attention tests pass, nothing cancelled. `17-flight`, qwen36-iq4, 24,000 tokens, limit 3: reads 63.1, writes 5.08, nothing cancelled, reply uses drafts normally (155 of 199). Limit 2 and lfm25 running. App branch now has this patch with limit 2 (not built).
- **The graphics chip is held back by a power limit.** While reading: 1,050 of 1,250 MHz, `throttle_reason_pl1` = 1, chip 14.9 W although `intel-rapl:0` allows 20 W. The earlier "throttling ruled out" was for the slow attention alone, not for this workload. Looking for the source of the 15 W. llama-server itself uses no processor time while reading; the cores draw 2.35 W, other programs (Proton, terminal) are awake.

## 2026-12-31 04:46, `GGML_VK_MAX_IN_FLIGHT=2` is the choice
- 24,000 tokens, one run each, nothing cancelled, same replies: qwen36-iq4 limit 2 63.5 / 5.01, limit 3 63.1 / 5.08; lfm25 limit 2 95.4 / 9.40, limit 3 95.3 / 9.40. Limit 2 has the shorter waits.
- Running: short prompts. Then `bench/stage11.sh`: builds `webui-local-models:tuned` and tests both models through llama-swap. The live app is not touched.
- Asked the user to give access to the 15 W limit (`intel-rapl-mmio:0/constraint_0_power_limit_uw`); no answer yet. Do not change it without their answer. Test when given: 15 against 20 W, long text, both models, watch temperatures, put 15 W back.

## 2026-12-31 05:06
- `17-flight` short (about 2,180 tokens, one run): qwen36-iq4 limit 2 78.6 / 6.42, limit 3 84.3 / 6.41; lfm25 143.3 / 12.36 and 144.1 / 12.36. Nothing cancelled. Whether limit 3 really reads short prompts faster on qwen needs repeats.
- `webui-local-models:tuned` builds, starts and answers the short question with qwen36-iq4 (80.6 / 6.32). Rest of `stage11` running.
- NEXT TARGET, writing with a long context (6.4 falls to 5.0 for qwen36-iq4, 12.4 to 9.4 for lfm25 from 2K to 24K). One attention step for 3 queries takes 12.3 ms at 24K. Reading its 50 MB of K and V twice over would take about 2 ms, so there may be room. First measure the share of each operation while writing at 24K (perf logger, `-ub 512` so that a batch as one job stays under 20 s), then decide.

## 2026-12-31 05:15, the app's new image passes end to end (`webui-local-models:tuned`)
- Through llama-swap, nothing cancelled, all four replies sensible: qwen36-iq4 2,178 tokens 80.6 / 6.32 and 23,997 tokens 65.9 / 5.26; lfm25 2,171 tokens 124.2 / 11.03 and 24,016 tokens 89.9 / 9.24 (lfm25 ran last, on a warm chip).
- Not live: the running app still uses `:latest` (= `:original`). The user decides when to switch.

## 2026-12-31 05:20, where writing time goes at 23,000 tokens (`results/profile-*-write.txt`)
- qwen36-iq4, one step of 3 tokens, about 394 ms plus 90 ms for the drafts: flash attention about 100 ms (8.9 ms a layer), experts about 90, output layer 28, the other q8_0 matrices about 65.
- lfm25, one step of 1 token, 82 ms: flash attention about 26 ms, experts about 48, output layer 15.
- So the old shader at small batches is the target. Ideal is about 2 ms a layer (50 MB of K and V at about 25 to 50 GB/s). First a sweep of its block shape at 1 and 3 queries.
- 05:30: one attention step at 24K, old shader: 1 query 4.3 ms, 3 queries 13.7 ms (head size 256, 2 K/V heads); 1.9 and 6.9 ms (64, 8 heads). Three tokens cost three times as much as one because each reads K and V again. llama.cpp can fold several tokens into one block (`gqa_tok`), but only if the block has at least 2 x 8 rows, and Intel gets 8. Running: `results/small-batch-tiles.txt`, then `results/small-batch-tall.txt` with blocks of 16 and 32 rows.

## 2026-12-31 05:45, no block shape helps writing
- 36 shapes for 1 and 3 queries at 24K (`results/small-batch-*.txt`): default 4.3 / 13.4 ms, best other 8,4,32 at 4.3 / 12.8 ms (4%, and slower for head size 64). Blocks of 16 and 32 rows, which would share K and V between tokens, are 2 to 18 times slower: the register shortage again. Shared-memory staging is slower everywhere.
- What is left is another method for small batches (matrix products over all tokens and heads at once, reading K and V once). Measuring its lower bound with `bench/stage14.sh`. At best about 13% faster writing for qwen36-iq4 at 24K and nothing at short contexts.

## 2026-12-31 05:55, lower bound for a new writing path (`results/decode-bound.txt`)
- K x Q at 24,576 rows, both K/V heads: 1 column 0.48 ms, 3 columns 3.6, 8 columns 3.6, 24 columns 2.0 (3 tokens x 8 heads each in one product). With softmax and the V half of about the same cost: about 5 ms against 13.4 ms now for 3 tokens. Over 11 attention layers that would save up to about 90 of 480 ms per step at 24K.
- The catch: these products need K in plain order and V transposed. Copying them costs too much for each step (the present matmul path takes 53 ms at 1 query, mostly fixed cost). So: use K straight from the cache when the row list is simply 0, 1, 2, ..., and a new shader for V x scores that reads the cache through the list, without a transposed copy. Next: write and time that shader alone; stop if the whole step is not under 9 ms.
- Running: `17-flight` on short text, 3 rounds, to choose between limits 2 and 3.
- Why the matmul path takes 53 ms at 1 query: it runs 16 products with one column each. `~/llm-work/fold.py` (applied to `src-drain`, not built yet) packs all heads of a K/V head into one product. `bench/stage15.sh` builds, checks and times it after `18-flight-short`.

## 2026-12-31 06:10, limit 2 or 3
- `18-flight-short`, medians of 3: qwen36-iq4 limit 2 78.8 / 6.46, limit 3 79.4 / 6.47; lfm25 143.2 / 12.08 and 144.1 / 12.21. Within 1%, same replies: limit 2 stays, for its shorter waits.
- The packed version (`fold.py`) had a compile error; fixed, `stage15` started again.

## 2026-12-31 06:12, heads packed (`results/fold-1.txt`; 2029 of 2029 checks pass with the new path from 1 query)
- One step at 24K, head size 256, ms, packed / old shader: 1 query 25.3 / 4.3, 3: 16.2 / 12.8, 8: 17.4 / 31.9, 16: 22.3 / 104. Before packing the new path took 52.9, 52.9, 52.9, 37.7.
- So it now wins from about 4 queries on, but not at 3. Fixed cost, mostly copies of K and V, is about 10 ms. Trying the tiled transpose (`fold-2`).

## 2026-12-31 06:20, writing stays on the old shader
- With the tiled transpose (`results/fold-2.txt`, 24K, head size 256): 3 queries 13.0 ms against 12.8 with the old shader, 8: 13.9 / 31.9, 16: 19.0 / 104. Head size 64: 8: 16.8 / 15.0, 16: 21.9 / 30.5. The limit for going on was 9 ms at 3 queries, so this stops here.
- Left for later: skipping the copies of K and V (about 5 ms) when the row list is 0, 1, 2, ... Needs reading the list on the processor while the commands are recorded, which is wrong as soon as recorded commands are used again. At most 11% faster writing at 24K for qwen36-iq4.
- In `src-app` now: packed heads up to 64 queries, tiled transpose, matmul path from 4 queries (head size 128 and up) or 9. `bench/stage16.sh` builds, runs all f16 attention tests and both models. If clean: freeze and prepare `ABLATION.md`.

## 2026-12-31 06:35, two faults found by the full check
- `src-app` with packed heads: 3747 of 3749. Both failures: a token that may see nothing (kv 2560, nb 4) gave NaN, because soft_max divides 0 by 0. The path had this fault for batches of 9 and more all along; the tests only had such rows with 4 queries. It is not known to have happened in the server.
- Reading the shaders showed a llama.cpp bug as well: the large soft_max combines its maxima wrongly (`upstream/llamacpp-vulkan-softmax-large.md`).
- Fixed both in the three shaders, 48 cases added (4 to 128 queries, 2,560 and 20,480 cells). The image `:tuned` was built BEFORE this fix and has to be rebuilt. `stage16` running again, now with all SOFT_MAX tests.
- 06:27: texts for the final tests are in `~/llm-work/heldout` (`bench/heldout.py` fetches them): prose, code, chat, each short and long. Not in the repository, because the chat texts come from real people. Token counts still to be checked (aim: 2,000 and 24,000) with one trial run before the freeze. Do not use them for tuning.

## 2026-12-31 06:45, everything clean; the setup to freeze
- `src-app`: 3797 of 3797 f16 attention tests, 241 of 241 SOFT_MAX tests, nothing cancelled. `19-packed`, one run: qwen36-iq4 24,003 tokens 63.5 / 5.02, 2,184 tokens 78.5 / 6.36; lfm25 24,022 tokens 95.6 / 9.40, 2,177 tokens 142.8 / 12.30. Same as before within 1%, as expected: the packed heads only touch batches of 4 to 64.
- Last ideas: other block shapes (nothing), limit 3 (under 1%), packed heads (no change in these tests). Tuning has levelled off, except for the 15 W limit, which waits for the user.
- Rebuilding `:tuned` with this patch and testing it (`stage11`). Then write the plans for `ABLATION.md`.
- `bench/ablation_plans.py` writes the setups of the final tests (16 for qwen36-iq4, 14 for lfm25). Still missing: build `newest` (newest llama.cpp release), image `:tuned-oldmesa` (original image with the patched llama.cpp), a runner in random blocks, one trial of each setup. `--device none` for "processor" has to be checked in the trial.

## 2026-12-31 07:15, `:tuned` rebuilt with the softmax fix
- End to end through llama-swap: see the last lines of the `stage11` run; result told to the user, who decides when to switch. Trials of the final setups (`stage17`, results `trial-*`) run next. `bench/analyse.py` and the changes to `ABLATION.md` were made before any final data.

## 2026-12-31 08:03, trials done, final tests NOT started
- All 30 setups tried once on a short held-out text: A and "minus new Mesa" cannot load either model; everything else runs, gives sound replies of 256 tokens and has power data. Held-out texts: 1,808 to 2,191 and 20,842 to 25,892 tokens.
- One trial gave a reason to look again before freezing: lfm25, short, reads 158 without the attention fix and 142 with it. The tuning runs had the same sign (old attention 150 to 155, new 142 to 147), which I had put down to the waiting. To be decided by the operation timings (`bench/stage18.sh`, `results/heads.txt`) and `bench/text.txt`, not by held-out texts. This use of a held-out trial has to be stated in the report.

## 2026-12-31 08:10, one attention step, new against old, with row lists (`results/heads.txt`, nothing cancelled)
- Small heads (lfm25's layout): new is 2.0 to 3.0 times faster from 2,304 cells on at every batch size; at 1,024 cells equal for 2,048 queries and slower for 128 (11.0 against 8.2 ms). Large heads (qwen36-iq4's): 7 to 13 times faster everywhere. So "small heads do not profit" was wrong.
- But these tests use random masks. In the server the mask of a first batch is a triangle, and the old shader skips blocks that are fully hidden (`flash_attn_mask_opt.comp`), about half of the work; the new path does not. That could make them equal on short prompts, not slower.
- Next: `20-heads-lfm25` on `bench/text.txt`, 4 rounds, to see whether the trial's difference is real.

## 2026-12-31 08:50, lfm25 on short prompts: the loss is real and explained
- `20-heads-lfm25`, `bench/text.txt`, 4 rounds: reads 156.6 (156.0 to 156.7) without the new path, 139.9 (139.4 to 140.5) with it.
- Profile, 1,889 tokens at 2,048 cells: one attention step 98 ms old, 203 ms new. The old shader skips blocks the causal mask hides, about half in a first batch. The new path also looks slow at exactly 1,024 and 2,048 cells (117 ms at 2,304), probably cache conflicts at powers of two; not looked into.
- Fix in both trees: with heads under 128 the new path is used only if the context has at least twice as many cells as the batch has tokens. qwen36-iq4 is not affected (7 to 13 times faster with the new path).
- Running: `bench/stage19.sh` (build, image, all attention tests, repeat, one long run). Then `bench/final.sh`.

## 2026-12-31 08:47, FREEZE; the final tests start by themselves
- lfm25 short with the new rule: 156.6 against 156.0 without the new path (was 139.9). 3797 of 3797 attention tests pass.
- `bench/start-final.sh` waits for the long run of `stage19`, checks it, tags the images `:final` and `:final-oldmesa`, and starts `bench/final.sh` as user service `llm-final` (log `results/final.log`, about 30 to 35 hours). Data: `results/final-{short,long}-{qwen36-iq4,lfm25}.jsonl`.
- WHILE IT RUNS: no builds, no other benchmarks, no rebuilding of images, no change to `bench/serve.py`, `power.py`, `run.py`, the plans or `ABLATION.md`. Heartbeats only look: `systemctl --user status llm-final`, `tail results/final.log`. If it stopped (restart, crash): get power access from the user if needed, then `bench/final.sh TURN` with the first unfinished turn; remove no data, note the interruption.
- Afterwards: `bench/analyse.py results/final-*.jsonl`, perplexity for each setup, report, 20 W test if the user allowed it, then delete the heartbeat job.

## 2026-12-31 08:55, from the user
- The user ran both commands: `intel-rapl-mmio:0/constraint_0_power_limit_uw` is now writable (until the next restart; still 15 W), and the live app runs `:tuned` (image `3ff7f7a6d626`). The user said yes to the test at 20 W AFTER the final tests: both models, 15 against 20 W, watch temperatures, put 15000000 back at the end and check it. Do not touch the limit during the final tests.
- The app restarted at 08:53 during the long check run of `stage19`, which is not final data.
- 09:06, from the user: someone may use LibreOffice on this account during the final tests; nothing heavy. State it in the report as a limit. When analysing, look for runs that stand out within their round, but do not drop any for that reason.
- 09:58: timetable given to the user: a turn takes about 6 hours; turns end about 15:00, 21:00, 03:30, 10:00, 16:00, 22:00 (Jan 1); report on the morning of Jan 2. THE USER ASKED FOR AN UPDATE when the estimate gets better: tell them after the first long round of qwen36-iq4 (about 13:00) and again after turn 1, and whenever it moves by more than an hour.
- 10:25, idea for AFTER the final tests: writing may have more room. The user's Pixel 11 Pro writes 14 to 15 tokens a second (22 cool) with MiniCPM5-15B-A2.5B, more active parameters than lfm25 (12.5 here). Estimate: lfm25 needs about 1.3 GB per token, so 12.5 is about 16 GB/s of the 42 GB/s that one DDR5-5200 channel gives on paper (one slot in this laptop, from memory, to be checked). Measure real memory speed for processor and graphics, then where a writing step waits. Asked the user which phone app and which quantization.

## 2026-12-31 10:35, ORDER AFTER THE FINAL TESTS (decided by the user)
Everything that needs this laptop comes first, everything that can be done on another device later. Commit and push all results.
On this laptop, in this order:
1. Check that all `results/final-*` files are committed and pushed.
2. 15 W against 20 W (both models, short and long, watch temperatures, put 15000000 back and check it). Needs the access the user gave, which ends with a restart, so this is first.
3. Answer quality: perplexity on a held-out text for every setup that loads.
4. Writing speed: real memory speed for processor and graphics, and what a writing step waits for. If a gain comes out of it: build, all checks, and the same tests for the changed setup.
5. Collect what only this laptop knows: memory modules, versions, logs, kernel messages.
Later, anywhere: `bench/analyse.py`, the report, tidying the patch, texts for upstream (posting only with the user's go-ahead).
- 11:07: first processor-only long run took 1,508 s (17.9 read, 3.18 write). New estimate: first long round done about 13:30, turn 1 about 16:00, all about 23:30 on Jan 1 (told the user). Request timeout raised to 5,400 s for the next parts; check the running round for "timed out" (D and E on the processor).
- 13:55: rule added for setups that fail on all three long texts: not run in long rounds 4 to 6 (see `ABLATION.md`, changes after the start). First long round of qwen36-iq4 done: cancelled were D and E on graphics, "minus attention fix", "minus waiting".

## 2026-12-31, PUBLISHING (the user wants an ACADEMIC paper)
- Open calls found: EuroMLSys 2027 (paper February 10, 2027 AoE, answer March 2, workshop April 19 in Rabat, one author must attend and present; AI use must be disclosed) and ICPE 2027 Emerging Research (listed as February 1, 2027 AoE; May 24-28, Gothenburg, one author must attend). Closed: ISPASS, ICPE research, MLSys, AccML 2027.
- arXiv: new submitters need an endorsement; significant AI use must be reported, AI is not an author.
- The user is the author, submits and answers for every line. Nothing is submitted or posted without their go-ahead.
- Angle: a driver time limit silently turns replies into garbage; cause, fix, controlled measurements. Weakness: one laptop, two models. Related work to read: arXiv 2612.41490 (energy meters), 2612.28002 (tokens per second), 2609.08307 (edge hardware), 2608.08730 (WebGPU dispatch), 2612.43328 (Vulformer, Vulkan), 2610.22520 (soft errors).
- PUBLISHING, updated: the user cannot or does not want to travel: only archival peer-reviewed venues without presentation, or with remote presentation. TMLR ruled out by the user. Proposed: Software: Practice and Experience (Wiley; open access optional, about $5,120), backup Performance Evaluation (Elsevier). Fees and length limits not confirmed on the author pages. EuroMLSys and ICPE dropped.
- Second machine: the user's desktop is an F or KF processor (no built-in graphics), the Gaudi2 server does not apply. So the paper is a case study of one laptop; claim only what was shown here.
- 14:20: SECOND MACHINE: the user's own laptop, i7-1370P, 32 GB at 4800 MT/s. The user wants the FULL set of 540 runs there, with all things as equal as possible (same system version, kernel, plan, texts, settings), analysed separately. This laptop's state is in `machines/framework-i5-1334u.txt`. Open: its system, free disk space.
- SECOND MACHINE: scripts are in `machines/` (setup.sh, run.sh, final.sh, bundle.sh, plans.py, record.sh). Written, only partly tested (syntax, plans, texts, versions); setup.sh has never run on a fresh system. The laptop is new and empty, the user updates its BIOS, then installs Fedora 45 on the whole internal drive.
- TODO at the end of turn 1 (about 16:00): make the bundle without disturbing a run. Send SIGSTOP to the bash process of `bench/final.sh` ONLY (not serve.py) during the last run of a part, wait until serve.py has ended, run `machines/bundle.sh ~/llm-work/bundle`, then SIGCONT at once and check that the next part starts. Then copy the folder to the other laptop (network or USB drive).
- Open: how results get pushed from the second laptop (its own access, or copy them here).
- 14:27: `~/llm-work/bundle-gap.sh` runs in the background: it holds final.sh (state T is intended until about 16:00), packs the bundle after the lfm25 long part of turn 1, then sends SIGCONT, also if packing fails. If final.sh is still in state T and no serve.py runs: `kill -CONT` its MainPID by hand.
- 14:45: the user will let another Claude session set up the second laptop: `machines/HANDOFF.md`. `rebuild.sh` builds everything there from source, `compare.sh` proves it is the same (the app's files came out identical in two builds here, except `libllama-server-impl.so`). The bundle from here is now only a fallback; it is still made after turn 1. That laptop pushes to the branch `i7-1370p`.
- Note for the report: the plain llama.cpp setups (D, E) run with Mesa 26.3.3 (Fedora), our setup with 26.1.6 (Debian backports).
- 14:15 to 14:50: my own light work ran next to the final tests (reading files, short containers for versions and checksums; no builds). Affected: the end of the short and the start of the long lfm25 part of turn 1. When analysing, compare turn 1 of lfm25 with the later turns; keep the runs. No more such work during runs.
- 15:27: first long lfm25 round: Full 87.6 read, 9.04 write, clean. "minus waiting": work cancelled 25 times, so the 20 s limit also hits lfm25. "minus new Mesa" on the long text: `decode() failed: ErrorOutOfDeviceMemory` (HTTP 500 in the results), short texts work at 12 to 15 tokens/s.
- 16:23: TURN 1 DONE (90 runs, 7 h 26 min), bundle packed in the gap in 14 s (`~/llm-work/bundle`, 2.4 GB), turn 2 running. Timetable told to the user: turns end about 23:00, 05:45, noon, 17:45, 23:15 on Jan 1 (turns 4 to 6 shorter if setups are skipped); laptop work done about 05:00 to 07:00 on Jan 2. Tell the user if it moves by more than an hour.

## 2026-12-31 21:27, NEW ORDER from the user: after turn 3 (about 05:30 on Jan 1) investigate WRITING SPEED, before turns 4 to 6
- `~/llm-work/stop-after-turn3.sh` runs in the background and stops the service `llm-final` after turn 3. If it is gone (restart), do this by hand.
- Steps: (a) real memory speed, processor and graphics; (b) time per part of one written token (attention, experts, output, waiting); (c) graphics clock and power while writing; (d) upper bound for the biggest part. Then build only what the numbers support. Cheap ideas: one draft token, writing on the processor after reading on graphics, skipping the K/V copy.
- Rules for what happens with the final tests afterwards, and when to stop: `ABLATION.md`, changes after the start.
- 15 against 20 W stays after the final tests; do not touch the limit before.
- The second laptop: set up, but do NOT start its 540 runs until our setup is final.
- 21:28: CHANGED by the user: the pause comes after turn 2 (about 22:55 tonight), script `~/llm-work/stop-after-turn2.sh`. Afterwards either pursue what the investigation finds (then final tests again from turn 1) or go on with turn 3: `bench/final.sh 2` as the service `llm-final` (see `bench/start-final.sh` for the command). No approval needed for either; tell the user which one and give a timetable.
- 21:33: the user decided to drop garbage runs. At 21:36 the user chose the shorter design in `ABLATION.md` for the case that our setup changes. Deadline on this laptop: 06:00 on January 2. Investigation until 06:30 on January 1 at the latest; if nothing is found, turn 3 should start by about 01:30.
- 21:55, PREPARED for the investigation (from the existing profile `results/profile-LFM2.5-24B-A2B-UD-Q4_K_XL-ub512-faon-write.txt`, nothing new run). Tools: `bench/membw.c` (processor memory speed), `bench/opsum.py` (median step by operation).
  - Correction: lfm25 reads more per token than the 1.3 GB guessed at 10:25. GB/s from sizes and times: output layer 278 MB in 9.05 ms = 31; `MUL_MAT_VEC q4_K 6144x2048` 32; experts up/gate (q4_K) 32; experts DOWN (q5_K, 36 x 423 us) only **20**; attention at 23,040 cells 27. Most steps are near the real memory speed already.
  - **Lead 1, time outside graphics operations:** operations add up to 82 ms a token at 23K, but the server wrote 9.0 to 9.4 tokens/s (about 108 ms) on long texts. On short texts about 80 ms against about 65 ms (82 less the attention). So 15 to 25 ms a token may go to the processor side, waiting, or clock ramp-up. Profiler runs differ from normal runs, so measure this first.
  - **Lead 2, experts DOWN matrices:** at 32 instead of 20 GB/s they would save about 5.5 ms (7%). Look at the `MUL_MAT_ID_VEC` shader for q5_K and q6_K.
  - Order: membw with 1, 2, 4, 6, 10 threads; profile both models writing 64 tokens on a short text (BUILD=app, MAX_IN_FLIGHT=2); wall time per token against the sum; graphics clock and throttle flags while writing.
- Writing on the processor after reading on graphics was already tried without gain (`LESSONS.md`); do not repeat it without a new reason.

## ORDER from the user, 2026-12-31 evening (replaces earlier rules about 06:00)
- Substantial gain found: validate it, then go straight on with the planned tests (shorter design). Do NOT pause by yourself: go on until the user says pause, probably about 06:00. No substantial gain: go on with turn 3.
- Pause: `bench/pause.sh after` (finish the current run) or `now`. Go on: `bench/pause.sh go`, after a stop or restart `bench/go.sh TURN`.

## 2026-12-31 evening, the i7-1370P (Lenovo 21F7S2GQ00) runs, and a new main suspect for writing: POWER
- Set up, all app files identical, kernel and packages match. Trials (Full, short): qwen36-iq4 116.9 read, 8.39 write; lfm25 187.5 and 13.65; clean. 540 runs started 21:25 (before the "wait" note reached it).
- Chip power while writing there: 13.9 to 14.0 W in all four runs seen, its MMIO long-term limit is 14 W. Only 9 to 20% faster writing than here in spite of probably twice the memory channels.
- Here the limit is 15 W and long texts average about 15 W too. So writing may be held back by power on both, not by memory. Test this FIRST in the investigation: clock and throttle flags while writing; then the user's 15 against 20 W comparison decides it (the limit may be changed only for that test; ask or wait for the user's word to do it earlier than planned).
- The user ALLOWED raising this laptop's limit from 15 to 20 W for a test tonight, right after turn 2 (not during it): `bench/power-test.sh`, about 30 minutes, then profiles (see "PREPARED for the investigation"). Afterwards the limit must read 15000000. This allowance is for the test, not for using 20 W from then on.
- The user was asked to stop the 540 runs on the i7 until our setup is final; `machines/WRITING.md` is its task.
- CHANGED: the i7 does not wait. It does `machines/WRITING.md` first (about 2 hours), then goes on with the 540 runs by itself. News for it goes into `machines/ORDERS.md` on main; if our setup changes, write there what to build and which runs follow.
- `patches/src-app.patch` had never been committed (no `src-app.base`, so autosave skipped it), found by the session on the i7. Now saved as `patches/llama-intel-attention.patch` (as in the app) and `llama-intel-attention-tests.patch` (the added test cases); together identical to `~/llm-work/src-app`.
- News from the i7 session: `machines/NEWS-I7.md` on branch `i7-1370p` (`git fetch origin && git show origin/i7-1370p:machines/NEWS-I7.md`). The user wants it read about once an hour and before any memory optimization. Our news for it: `machines/ORDERS.md` on main. Neither writes to the other's branch.

### 2026-12-31 22:26 Writing: what the i7 found, and the first candidates

Turn 2 is still running, so nothing heavy has run for this yet. From the i7's news: writing is mostly held back by power (to be checked here at 15 and 20 W), and two graphics steps read memory well below what the chip manages.

1. `qwen36-iq4`, output layer (q6_K, 248320 x 2048). In the profile here (long text, draft of two): 24.2 of 31.1 ms per draft step and 31.6 of 315 ms per check step. That is about 80 of 380 ms per cycle, more than the 10 to 12% first estimated.
2. `lfm25`, expert down projection with the sum (q5_K).

`~/llm-work/src-write` is the app's source plus switches (environment variables) for both steps: integer or float version, rows per group, group size, subgroup size. `bench/write-ops.sh` times them. Not built or run yet. `bench/membw.c` is the i7's corrected version, `bench/opbw.py` and `bench/writephase.py` are also from there.

### 2026-12-31 22:45 More ideas for the output layer of `qwen36-iq4`

- Store the output layer as q8_0 instead of q6_K (about 540 instead of 417 MB). At the 31 GB/s of the good steps that is about 17 ms instead of 24. Needs a check of answer quality and memory use. Only if the switches in `bench/write-ops.sh` don't bring q6_K close to that.
- One draft token instead of two (one output layer step less per cycle); compare on the tuning texts.
- Only the output layer on the processor. Both chips share the power limit, so no gain is expected without measuring.

### 2026-12-31 23:20 15 against 20 W on this laptop: writing 5 to 6 % faster, reading unchanged

`bench/power-test.sh 3`, 23:02 to 23:19, finished setup, short tuning text, 256 tokens written, order alternating. Limit back at 15 W (checked).

| tok/s (3 runs each) | 15 W | 20 W | |
|---|---|---|---|
| lfm25 writes | 12.28, 12.11, 11.67 (mean 12.02) | 12.92, 12.68, 12.79 (12.80) | +6.5 % |
| qwen36-iq4 writes | 6.84, 6.86, 6.87 (6.86) | 7.13, 7.23, 7.31 (7.22) | +5.3 % |
| lfm25 reads | 156.0 to 156.3 | 156.2 to 156.3 | none |
| qwen36-iq4 reads | 97.1 to 97.4 | 97.4 to 97.5 | none |

Graphics clock while active (samples every 0.5 s over whole runs, reading, loading and writing together): at the 1250 MHz maximum in 49 % of samples at 15 W and 82 % at 20 W; power throttle flag in 33 % and 0 %. Highest temperature 82 C.

So power is a small limit here, unlike on the i7 (21 to 27 % less time per token with 30 instead of 14 W). At 20 W the throttle flag is never set, so more than 20 W should give little. What is left is memory, graphics code and time outside the graphics steps. Long texts were not tested.

### 2026-12-31 23:55 Output layer of qwen36-iq4: twice as fast for one token

`results/23-write-ops.txt` (one pass) and `results/24-write-q6k.txt` (forwards and backwards), 15 W, q6_K 248320 x 2048, ms for 1, 2 and 3 tokens at once:

| | 1 | 2 | 3 |
|---|---|---|---|
| as it was (integer shader, 1 row per group) | 28.5, 29.1 | 28.8, 29.3 | 33.5, 33.1 |
| float shader, 4 rows | **14.2, 14.3** | 20.8, 20.9 | 40.3, 40.6 |
| integer shader, 4 rows | 24.4, 23.9 | 22.4, 21.8 | **24.9, 23.6** |
| 8 rows, float | 13.8, 14.1 | 52.3, 53.2 | 94.9, 96.6 |
| 8 rows, integer | 23.2, 23.8 | 22.4, 22.4 | 25.7, 24.8 |

14.2 ms is about 29 GB/s. Written into `src-write` (Intel integrated graphics only): one token float with 4 rows, more tokens integer with 4 rows. Not built yet.
The one-token case is used in every draft step, the three-token case in every check step. Expected: about 28 of 380 ms per cycle on long texts (an estimate).

The timings of the expert step in `23-write-ops.txt` are invalid (the speed test repeats only the last addition). Timed in the real model instead: `bench/write-moe.sh`, `results/25-write-moe.txt`.

### 2027-01-01 00:30 Two fixes together: writing 10 to 16 % faster in the real server

`src-write` (build `write`) against `build/app`, both in `llm-dev` (Mesa 26.3.3), 15 W, short tuning text, two rounds, `results/26-new-*.jsonl`, `bench/new-vs-before.sh`.
Fixes: (1) q6_K output layer, float shader with 4 rows for one token, integer shader with 4 rows for more; (2) expert down projection with sum: 16 lanes instead of 32 per subgroup (lfm25 profile: 15.1 to 8.7 ms per token). 8 lanes is WRONG for q6_K (fails the checks, divides blocks by zero), do not use. Checks: MOE_DOWN_SUM 79/79, MUL_MAT_ID 1798/1798, MUL_MAT q6_K 110/110.
Replies differ in wording from before (rounding); answer quality must be compared (perplexity) before this is adopted.

Third candidate: gate+up of the experts in qwen36-iq4 (iq3_s), 57 of 315 ms per check step at about 11 GB/s. The fused kernel is refused for more than 2 tokens and for types that use the integer shader (limits from an RTX 5090). Switches `GGML_VK_MOE_GU_ANY`, `_TOK`, `_SG`; `bench/write-gateup.sh`, `results/27-write-gateup.txt`.

### 2027-01-01 00:45 qwen36-iq4, first expert step: fused kernel rejected; next idea table copies

`results/27-write-gateup.txt` (ms per check step of 3 tokens, short text): iq3_s gate and up 56.5 as it is, 809 with the fused kernel (780 with 16 lanes), 53.6 with the float shader instead of the integer one (but q3_K gets slower in draft steps). Correct but rejected: the original limits hold here too.
The 16-lane down+sum step also helps this model: iq4_xs 25.3 instead of 34.9 ms per check step.
Next, `bench/write-iq3s.sh`: every workgroup (8 lanes, 8 rows) first copies a 512-entry table, 64 loads per lane, about as much as the rows themselves need. Try 16 and 32 rows and 32 lanes.

### 2027-01-01 01:10 Third fix, attention closed, code frozen for the deciding run

- **Third fix:** iq3_s expert gate and up, integer shader with 32 instead of 8 lanes per workgroup (fewer loads per lane for its 512-entry table): 56.5 to 33.4 ms per check step of 3 tokens. 16 and 32 rows are far slower (108, 301), 4 rows 37.8.
- **Attention for writing, closed.** Widths and block shapes in `results/29-fa-width.txt`. 16 x 16 threads looked 23 % faster but FAILED 56 of 116 checks: with enforced subgroups and a row split, the threads of one row must be exactly one subgroup, or the rest of the row is dropped. All valid settings are slower than the default. LESSON: check correctness before believing a speed-up; a kernel that skips work is fast.
- **Level reached:** what is left offers under 5 % each by estimate (q8_0 matrices at 25 to 27 GB/s, iq4_xs down at about 20), except attention with 3 queries, where every idea tried has failed.
- **Patch:** `patches/llama-intel-writing.patch` on top of `llama-intel-attention.patch`, test cases in `llama-intel-writing-tests.patch`. About 20 lines, only for Intel integrated graphics. Three changes: q6_K matrix-vector (4 rows, float for one column), down+sum with 16 lanes, iq3_s with 32.
- Running: `bench/decide.sh` (checks, `results/30-*`: short and long tuning text, one and two draft tokens, perplexity fed 1 and 3 tokens at a time). If good: image, end-to-end check, new plans, shorter design, orders for the i7.

### 2027-01-01 02:10 Decision: new setup, shorter final tests

See `ABLATION.md` (same time) for numbers and reasons. `bench/image2.sh` builds `:final2` and `:final2-oldmesa` and asks both models through the whole app. Then `bench/go2.sh` starts the shorter tests (service `llm-final`, output `results/final2.log`, pause with `bench/pause.sh`). About 17 hours. After a restart of the computer: power permissions first, then `bench/go2.sh`.

- 02:23 image checked through the whole app (`:final2`, same Mesa 26.1.6), final tests of the shorter design started.

### 2027-01-01 03:04 Queue after the final tests (all approximate, without pauses)

1. Rounds 1 to 6 (`llm-final`), about 19:30. 2. Failed variants with the new setup, starts by itself (`llm-failed-wait`), about 20:45. 2b. Plain llama.cpp in our image (`llm-plain-wait`, `bench/final2-plain.sh`), about 1 h 20; everything after it is later by that much. 3. 15 against 20 W on long texts (then check the limit reads 15000000), about 22:15. 4. Larger perplexity comparison, and at the same time `bench/small-get.sh` (20.2 GB; a download cannot change perplexity), about 00:15. 5. Hardware details, push, about 00:45. 6. `bench/small.sh`, done about 02:05 on January 2. 7. Last: `bench/final2-late.sh run` (six frozen round 3 runs, about 1 h 45), done about 03:50; only if it can finish before 06:00. The laptop is needed by its user at 06:00 on January 2.

### 2027-01-01 03:46 Handover of this laptop, January 2

The owner's priority: this laptop must work properly when it is handed to its user. The i7 has more time.
- Hard stop for tests: **06:00** (set by the owner, 2027-01-01 03:47; I had written 05:00). Don't start one that can't finish by then; the six moved runs go first, then Gemma, then Qwen3.5.
- Right after the last test, at 06:00 at the latest: stop what I started (`llm-awake`, `llm-autosave.timer`, waiting services), limit at 15 W, push, ask each model one question through the live app, then `bench/handover.sh` until every line says ok.
- The live app keeps its version (`:tuned`) unless the owner decides otherwise.

### 2027-01-01 04:06 Current queue (replaces the earlier ones)

1. `llm-final` = `bench/final2-rounds.sh`: six rounds with the originals, then the variants that failed before (237 runs). `llm-failed-wait` and `llm-plain-wait` are stopped, no longer needed. Pause with `bench/pause.sh`, go on with `bench/go2.sh`.
2. 15 against 20 W on a long tuning text, about 12 runs; then the limit must read 15000000.
3. Larger perplexity comparison, with `bench/small-get.sh` at the same time.
4. `bench/small.sh` (MiniCPM5, Qwen3.5-9B, Gemma 4 E4B), done about 04:35 on January 2. If time is short: leave out Gemma, then Qwen3.5, then MiniCPM5.
5. Hard stop 06:00, then the handover steps and `bench/handover.sh`.

Not run here: `bench/final2-late.sh` (six moved runs; i7 only).

### 2027-01-01 04:14 Added to the end of the queue

After `bench/small.sh`: `bench/final2-turn3.sh graphics` (10 runs, about 30 minutes, done about 05:05). Then `bench/final2-turn3.sh processor` only if at least 2 hours are left before 06:00. If time is short, `graphics` goes before Gemma.

### 2027-01-01 04:18 No fixed stop any more (owner): morning of January 2 is a soft target

Replaces every "hard stop" above. Queue: rounds and failed variants (`llm-final`), 15 against 20 W, perplexity with download, `bench/small.sh`, `bench/final2-turn3.sh graphics`, `bench/final2-turn3.sh processor`, done about 07:10 without pauses. Nothing is dropped because of the clock; pause when the owner says so. Then the handover steps and `bench/handover.sh`.

- 2027-01-01 04:20: `bench/final2-turn3.sh processor` now runs plain llama.cpp only (6 runs), the newest goes to the i7. End of all tests here about 06:15 on January 2 without pauses.

- 2027-01-01 04:21: the newest llama.cpp is back in `bench/final2-turn3.sh processor` (12 runs). End of all tests here about 07:10 on January 2 without pauses. Only the owner removes it.

- 2027-01-01 04:28: `bench/final2-turn3.sh graphics` has 12 runs now (newest llama.cpp, qwen36-iq4, long chat text added). End of all tests here about 07:25 on January 2 without pauses.

- 2027-01-01 04:33: `llm-queue` (`bench/queue.sh start`, log `results/queue.log`) starts experiments 3 to 6 after the 237 runs. After `bench/pause.sh now`: `bench/go2.sh`, then `bench/queue.sh start`.

- 2027-01-01 10:05: link check on the short chat text is off by +6.0 % (qwen36-iq4) and +6.3 % (lfm25) in writing for the unchanged old setup, reading within 2.5 %. Looked into: "C app as shipped, new Mesa", also unchanged, moved +3.0 % and -6.6 % on the same text. So it goes both ways and is no common drift. Speed went with the power drawn while writing (lfm25 old setup 18.6 -> 20.1 W, C 17.1 -> 15.1 W): a short reply lasts about 20 to 35 s, partly above 15 W on the short-term allowance, and how much of it is left differs from run to run. Replies are identical (same hash). Consequence: single short writing results can be off by about 6 %; compare averages over the six rounds only.

- 2027-01-01 12:05: round 4, plain llama.cpp in our image with qwen36-iq4 on the long novel text: failed as expected, but harder than in the old container. Work cancelled every 20 s from 11:52, then a graphics hang at 11:56 after about 16,400 of 25,500 tokens, "device lost", HTTP 500. The driver recovered by itself and the next test reads normally. Evidence `results/final2-gpuhang-2027-01-01.txt`. Same hang as on the i7 at 03:19; there it once froze the whole laptop. Four more runs of this kind are planned here: rounds 5 and 6, and two in turn 3 (old container). A freeze here needs the owner: restart, and both `chown` commands for the power counters.

- 2027-01-01 12:38: 10 risky known failures taken out (owner), total of the rounds and experiment 2 is 229. `llm-guard` (`bench/hang-guard.sh start`) runs and must be started again after a restart of the laptop. End of all tests about 03:10 on January 2 without pauses.

- 2027-01-01 19:05: six rounds complete (225 runs, one failure: plain llama.cpp, qwen36-iq4, long novel text). Statistics: `results/final2-analysis.txt` (`bench/analyse.py`).

### 2027-01-01 19:43 Experiment 3 (15 against 20 W) stopped: the 20 W setting has no effect any more

- Long texts, first pair of each model: same power at both settings (lfm25 15.7 W reading, 15.0 W writing; qwen36-iq4 15.4 and 15.0), same speed. Limit read back as 20 W in both places (`intel-rapl-mmio` and `intel-rapl`), yet after about half a minute the chip is held at exactly 15.0 W with the PL1 flag (`results/31-invalid-power-long-*`, `-watch.csv`).
- Control: the short test of the evening before, one pair, lfm25 (`bench/limit-check.sh`, `results/33-limit-check-*`): 16.1 against 16.5 W while writing, 11.75 against 11.91 tok/s, PL1 flag at both. The evening before: 17.2 against 19.1 W, no PL1 flag at 20 W. So something changed in between, not the length of the text.
- Not known what holds it. In between: 19 hours of load and the graphics hang of 11:56. Neither is shown to be the cause. A restart might bring it back; that needs the owner (and the two `chown` commands after it).
- The four runs are kept as invalid. The step is postponed, not dropped. Limit is 15 W, checked. The queue goes on with quality.

- 2027-01-01 20:41: `bench/quality-chat.sh wait` added as service `llm-quality2`, starts after the queue. End of all tests about 03:00 on January 2 without pauses.

- 2027-01-01 21:25: quality on the novel text, piece by piece (`bench/quality-pairs.py`, `results/32-quality-pairs.txt`): qwen36-iq4 -1.1 +/- 1.6 % and +0.8 +/- 1.2 %, no clear difference. lfm25 one token at a time **+0.84 +/- 0.44 %, worse in 12 of 15 pieces**: small, but probably real; three at a time +0.28 +/- 0.60 %. The chat text (`llm-quality2`) is the second look. If lfm25 is worse there too: find which of the three writing fixes does it (q6_K float output layer, 16 lanes in the expert sum), on a tuning text, after the tests.

- 2027-01-01 21:45: smaller models, MiniCPM5, long novel text: plain llama.cpp had graphics work cancelled, `hang-guard.sh` stopped it after 3 (21:33:52). The stopped server kept its graphics memory for a while, so the next two runs (code text, before **and** after) were killed for lack of memory while loading (kernel: out of memory, 21:34). Not a property of these setups: both are invalid and run again (`bench/last.sh`, service `llm-quality2`, before the chat quality test). Fixed: `bench/serve.py` waits up to 5 minutes until 20 GB are available before it starts a server.

### 2027-01-02 09:03 Out of memory at 01:59, caused by these tests

- 01:59:11 `hang-guard.sh` stopped plain llama.cpp (MiniCPM5, long code text). The stopped server still held its graphics memory. The next step, `quality-chat.sh`, loaded qwen36-iq4 at once: only `serve.py` had got the wait for free memory (21:50), the quality scripts had been forgotten, and their container was also not marked as the first to be closed.
- The kernel closed 12 programs between 01:59:16 and 01:59:30: the app's web page (`webui-local`), the terminal with the Claude session, the PDF viewer, parts of the desktop, and the test itself. No restart, no graphics hang. The web page was started again at 09:03 and answers.
- Lost: the quality test on the chat text has not run. Everything before it is complete and pushed.
- Fixed: every script that loads a model waits for 20 GB of free memory, does not start without it, and is marked to be closed first.
