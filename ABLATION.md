# Plan: leave-one-out tests of the final optimizations

Requested by the user on 2026-12-31. Starts when tuning has levelled off: the last three worthwhile ideas each gained under 3%, or none are left.
Fix this plan, the code (commit and image) and the settings before the first run. Record any later change here with its reason.

## Question
How much does each optimization add to the finished setup, for each model, and does it change the answers?

## Setups compared, for each model
1. **Out of the box** (asked for by the user; no tuning, no patches, default options):
   - **A. WebUI-Local as shipped:** `main` at `dbb17a47571053cc5b8814055a561cacc3353da5`, image `234cf0526258c0e867b`. It cannot load either model on graphics here, so that is reported as a failure to load, not as a speed.
   - **B. WebUI-Local as shipped, on the processor only,** which is what a user could fall back to.
   - **C. A with only the newer Mesa,** the smallest change that makes it load.
   - **D. Plain llama.cpp,** the same commit as the app (`5f7397193`), only the model named, once on graphics and once on the processor.
   - **E. The newest llama.cpp release** on the day of the freeze, run like D, so that we do not claim gains that upstream already has.
2. **Full:** everything we ship.
3. **Full minus one,** once for each optimization, putting only that one back to stock. Expected list, to be settled at the freeze: new Mesa, fixed flash attention shader, flash attention on, waiting between submissions, batch size, number of draft tokens (`qwen36-iq4` only).

Optimizations can depend on each other (large batches need the waiting). Where removing one breaks the setup, that is a result. Also remove such a pair together. Leave-one-out gains do not have to add up to the total gain, and the report must say so.

## Choosing settings and testing them are kept apart
- Settings are chosen only on the texts used so far (`bench/text.txt`, `bench/long.txt`).
- Final numbers come from texts not used for tuning: at least three each of about 2,000 and 24,000 tokens, of different kinds (prose, code, conversation), with licences that allow publishing.

## Measures
- Main: reading speed, writing speed, and total time for a fixed-length reply.
- Validity: work cancelled in the kernel log, and whether the reply is sound by a rule written before the runs. Invalid runs are reported as failures, never dropped or repeated until they pass.
- Answers: perplexity on a held-out text for each setup, and llama.cpp's own operation tests.
- Power (asked for by the user) **in every run of every setup: out of the box (A to E), Full, and each Full-minus-one**, from the processor's energy counters (`/sys/class/powercap/intel-rapl:*/energy_uj`): whole chip, cores, graphics, and the platform counter (`psys`) if it gives plausible values.
  - Energy in joules and average watts, separately for reading and writing; joules per token read and per token written; joules per whole request.
  - Idle power is measured for 60 seconds with the model loaded, before and after each block. Report energy both as measured and with idle taken off.
  - Counters are read about once a second and at the start and end of each phase, allowing for wraparound at `max_energy_range_uj`. Log how often the power limits are active.
  - The counters are Intel's own estimate for the chip. They leave out the screen, the storage and the power supply's losses, so this is not wall power.
  - They can only be read by an administrator by default. The user has to give their own account read access once per restart. Without it, report watts from the battery sensor in separate runs on battery, and say that the laptop may limit itself differently there.
- Also logged: clock, temperature, memory, swap.

## Number of runs and order
- Pilot: 5 runs of Full and of C per model and length, to measure the spread. The pilot is not reused as data.
- Then enough runs to detect a 5% difference with 80% power after correcting for the number of comparisons; at least 10 per setup for short texts and 5 for long ones. If that takes too long, report the smallest difference we could detect instead.
- Fresh server for each run, one discarded warm-up request, prompt cache off, temperature 0, fixed seed and reply length.
- Randomized blocks: every setup once per block, in random order, so that drift hits all of them alike. Nothing else running, mains power, start only below a fixed temperature.

## Changes to this plan, all made before the first run
- 2026-12-31: main test is the paired t test on logarithms instead of the permutation test. Reason: with 5 to 10 pairs the permutation test cannot give p below 0.002 to 0.06, so after correcting for about 45 comparisons nothing could ever count as shown. The permutation test is reported beside it. Holm covers the main measures (reading speed, writing speed, joules per request); the others are descriptive.
- 2026-12-31: one text per round, taken in turn (prose, code, chat), instead of all three in each round, to keep a block short. Rounds are therefore multiples of three: 12 for short texts, 6 for long ones.
- 2026-12-31: a reply is sound if it has at least 100 characters and 20 different words and no word makes up more than 30% of it (`sound` in `bench/analyse.py`).

- 2026-12-31: no separate pilot. The spread is known from the repeats made while tuning (`15-waits`, `18-flight-short`): mostly 1% or less between runs.
- 2026-12-31: idle power is measured for 20 seconds before every question instead of 60 seconds around each block, which gives a value for every run and saves about 5 hours.
- 2026-12-31: order: six turns of two short rounds and one long round per model (`bench/final.sh`), so that the data stay balanced if the tests have to stop early.
- 2026-12-31: the package power limit stays at the computer's own 15 W. A test at 20 W, if the user allows it, is reported separately.

## Changes after the start
- 2026-12-31 11:07: the script waits up to 90 minutes for a reply instead of 30 (`call` in `bench/serve.py`). Reason: the processor-only setups need about 25 minutes for the longest text, and a slow valid run must not count as a failure. It takes effect with the next part of turn 1; the running part (first long round of `qwen36-iq4`) keeps 30 minutes. If a run there ends with a timeout, it is repeated and both are reported. Nothing that is measured changes.

- 2026-12-31 13:55, after one of six long rounds, on a question from the user: a setup whose work was cancelled in each of the first three long rounds, which use each long text once, is not run again in long rounds 4 to 6 (`hopeless` in `bench/serve.py`). One clean run keeps it in. Reason: hours of running time for replies already known to be garbage. Known effect: failures of these setups are reported as 3 of 3 instead of 6 of 6. Speeds of valid setups are compared as before. Short rounds and setups that do not load stay complete.

- 2026-12-31, second computer (the user's own i7-1370P laptop, 32 GB), decided before any run on it: all 540 runs with the same plan, texts, images, builds, kernel and package versions (`machines/`). Our settings stay as tuned on the first computer. One argument follows the processor, as in the app itself: "B app as shipped, processor" gets one thread per core. The skipping rule is applied separately, results are analysed separately and not averaged together. The power limits stay as the maker set them and are recorded.

- 2026-12-31 21:27, during turn 2, decided by the user: the final tests pause after turn 2 of 6 (first said: after turn 3) for an investigation of writing speed, because tuning may not have levelled off. What raised the question: an estimate that writing uses less than half of the memory speed, and a phone that writes faster (not the results on the held-out texts). One lead did come from these results: a single draft token looks as good as two. The report must say so.
  - Only tuning texts are used in the investigation.
  - If our setup does not change: turns 3 to 6 follow unchanged, and all six turns are the data.
  - If it changes: the final tests start again from turn 1 with the new setup and its own leave-one-out variants. Turns 1 and 2 are then reported as an earlier stage and not mixed in.
  - Levelled off means: the largest remaining part could give less than 5% at best, or three ideas in a row gave less than 3%.

- 2026-12-31 21:33, during turn 2, before any result of a changed setup. Dropping the garbage runs and, at 21:36, the shorter design were decided by the user:
  - Setups with cancelled work in both of the first two long rounds (two different texts) are not run on long texts again. This replaces the rule with three texts. They are reported as failed 2 of 2. Their short runs stay.
  - **Shorter design, used if our setup changes** (this laptop is free until 06:00 on January 2): new setup and all leave-one-out variants that work: 6 long rounds (each text twice) and 6 short rounds. Out-of-the-box setups: 1 new long round with the third text, which with turns 1 and 2 makes each long text once; short rounds until each text was used once. Every new round also contains the finished setup of turns 1 and 2, which is the new setup minus the new improvement.
  - That setup is the check for joining old and new data: if its speeds on the same text differ from turns 1 and 2 by more than 3%, the out-of-the-box setups are run again on all texts.
  - If time runs out, whole rounds are cut (6 long rounds to 3, each text once), never single setups because of their results.
  - The unequal numbers of runs are stated in the report; each comparison is paired within rounds.

- 2026-12-31, during turn 2, decided by the user: the final tests may be paused on the user's word so that the laptop can be used, and go on later. A pause comes between two runs; a run stopped in the middle is dropped and repeated. This replaces cutting rounds at 06:00 on January 2. Times of pauses and restarts are in `results/final.log`. `bench/serve.py` skips setups that already have a result for the round.

- 2027-01-01 02:10, **result of the writing investigation: our setup changes**, decided by the rule above before any final run with the new setup, on tuning texts only (`results/2[2-9]-*`, `results/30-*`).
  - New part, "writing fixes" (`patches/llama-intel-writing.patch`, WebUI-Local branch `raptorlake-tuning` at `8026168`): q6_K matrices with 4 rows per group, expert down+sum with 16 lanes, iq3_s expert step with 32 lanes. Only for Intel integrated graphics. Same power limit, 15 W.
  - Tuning texts, tok/s written, before and after: qwen36-iq4 6.52 to 8.10 (2,200 tokens) and 5.20 to 5.76 (24,000); lfm25 about 12.1 to 13.6 and 9.48 to 10.34. Reading unchanged. One run each on the long text.
  - Perplexity on 1,536 tokens: 6.312 to 6.338 and 6.360 to 6.371 (qwen36-iq4, fed 1 and 3 tokens at a time), 12.011 to 12.056 (lfm25). Within the spread between the two ways of feeding the old build (0.8%), but all three went up; a larger comparison follows after the final tests.
  - Two draft tokens stay: one is 3% faster on the long tuning text but 1 to 5% slower on the short one.
  - The shorter design runs as described above: `bench/plans2.py`, `bench/final2.sh`. "Full" is the new setup; "minus writing fixes" is "Full" of turns 1 and 2. Out-of-the-box setups have had every short text, so they get only the long chat text (round 3 of 6). Not run again: on long texts what failed in both long rounds, on short texts what failed in all four short rounds (taken from the results by the script).
  - The attention step for writing was tried again and not improved.
  - Left: no other step offers 5% by estimate. This is the levelling-off point of this investigation.

- 2027-01-01 02:42, during round 1 of the shorter design, decided by the user: the variants that failed on both long texts with the old setup (both models "minus waiting" and "minus new Mesa", qwen36-iq4 "minus attention fix") run once on the same two long texts (prose, code) with the new setup, after round 6. So their failure is shown for the new setup too, not only carried over. Results in `results/final2-long-failed-*`, script `bench/final2-failed.sh`. Out-of-the-box setups that failed are not repeated, because they did not change.

- 2027-01-01 03:04, during round 1 of the shorter design, decided by the user: a before/after test on three smaller models that nothing was tuned for, after the other work on this laptop: MiniCPM5-15B-A2.5B (Q4_K_M, from its maker), Qwen3.5-9B and Gemma 4 E4B (UD-Q4_K_XL, Unsloth). Before: plain llama.cpp of the same version on graphics, default settings. After: our setup without any change for the model, no draft model. Three short and three long texts once each, 36 runs, 15 W. Written down before any run: the gain is expected mainly in reading long texts; the writing fixes concern certain number formats and expert models, so the two dense models may not write faster. All results are reported. If time runs out, Gemma is dropped first, then Qwen. Scripts `bench/small-get.sh`, `bench/small.sh`.

- 2027-01-01 03:37, round 1 of the shorter design, **design fault corrected**, decided by the user. Plain llama.cpp on graphics ("D" and "E") ran in the development container, not in the app's image: Mesa 26.3.3 instead of 26.1.6, GCC 16.2.1 instead of 14.2.0, Fedora 45 instead of Debian 13 libraries. There was no reason for it but convenience. It was noticed on December 31 and only noted, not corrected.
  - Correction: plain llama.cpp on graphics runs again in `:mesa26`, three short and three long texts, both models, 12 runs, after the failed variants (`bench/final2-plain.sh`, `results/final2-plain-*`). Every program file compared (server, libllama, ggml base, processor code) is identical to `:final2` by checksum except `libggml-vulkan.so`, where our fixes are; same commit, compiler, system and driver. These are the numbers for the main comparison with our setup. The settings differ on purpose: llama.cpp's defaults against ours.
  - The old "D" and "E" runs stay and are reported as what they are. E against D is a fair comparison of llama.cpp versions, because both ran in the same container.
  - "D" and "E" on the processor have the same fault (compiler and libraries, `-march=native`). "B" is the processor comparison built like our setup, with the app's settings.
  - The smaller models use `:mesa26` for "before" from the start, instead of the development container.

- 2027-01-01 03:45, during round 1 of the shorter design and before round 3, decided by the user: the six round 3 runs of plain and newest llama.cpp on the long chat text (D and E: processor for both models, graphics for lfm25) are moved to the very end, after the smaller models. They stay round 3 runs: same setups, text, results file (`results/final2-long-box-*`) and round label.
  - Reason: time, and their comparison with our setup is unequal anyway (03:37 entry). They still answer two questions between themselves: newest against pinned llama.cpp, and graphics against processor for plain llama.cpp.
  - Frozen: programs, container, text and plans by checksum, model files by size and date, in `results/final2-late-frozen.txt`. `bench/final2-late.sh run` refuses to start if anything changed.
  - To be stated in the report: they ran hours later than the other round 3 runs, not mixed with them. Each run stores its own time. If time runs out before 06:00 on January 2 they are the first to be left out, and that is stated too.

- 2027-01-01 04:05, during round 1 of the shorter design, decided by the user (table agreed): **the originals come back into every round.** The shorter design had left them out, so our setup would have been compared with originals measured on another day.
  - In all six rounds, short and long, mixed in random order with our setup and its leave-one-outs: "C app as shipped, new Mesa" and plain llama.cpp on graphics in the same image (`:mesa26`). Exception: plain llama.cpp with qwen36-iq4 on long texts once per text (rounds 4 to 6), because it gave garbage on both long texts before. "B app as shipped, processor": long chat text in round 3.
  - In round 1 the originals partly run after the others, because it had begun: for qwen36-iq4 and the short text of lfm25. To be stated.
  - This replaces the separate 12 runs of plain llama.cpp (03:37 entry) and makes the link to turns 1 and 2 unimportant for the main comparison. 227 runs in the rounds, then 10 of variants that failed before.
  - **Not run on this laptop: the six moved round 3 runs** (D and E, 03:45 to 03:50 entries), to make room. They stay planned on the i7.
  - For the figure: per model and text length, time to read the text and write 256 tokens; mean of six runs (each text twice), single runs as dots; garbage gets a label, not a bar. Processor versions and the newest llama.cpp come from turns 1 and 2, in a separate table.
  - Fault fixed in `bench/serve.py`: after a pause, finished runs of the new rounds would have been repeated (the check only knew the old file names). It had not happened yet. Nothing that is measured changed.
  - Scripts: `bench/plans2-rounds.py`, `bench/final2-rounds.sh`.

- 2027-01-01 04:14, during round 1 of the shorter design, on a request from the user: **turns 1 to 3 are rounded out for plain and newest llama.cpp on graphics in the old container (Mesa 26.3.3)**: short code and chat text for both models, long chat text for lfm25, 10 runs, last of all on this laptop. That gives two runs of each short text and one of each long text. qwen36-iq4 on graphics is left out on the long text (garbage on both others, rule of 13:55). The processor versions (12 runs, about 1 h 50) follow only if they can finish before 06:00. Labels stay "turn 3" / round 3; the actual time is stored with each run. This partly takes back the 04:04 decision to leave the moved runs out here. Script `bench/final2-turn3.sh`.

- 2027-01-01 04:18, decided by the user: no fixed stop at 06:00 on January 2 any more, the morning is a soft target. So turn 3 is rounded out completely for the old runs: graphics, now also plain llama.cpp with qwen36-iq4 on the long chat text (11 runs), and then the processor versions (12 runs). Still left out: newest llama.cpp with qwen36-iq4 on graphics on that text.

- 2027-01-01 04:20, decided by the user: on this laptop, turn 3 for the newest llama.cpp on the processor (6 runs) is left out; the i7 does it. In turns 1 and 2 it ran as fast as the pinned version here. So the newest version on the processor has turns 1 and 2 only on this laptop.

- 2027-01-01 04:21, decided by the user: the six turn 3 runs of the newest llama.cpp on the processor are back in on this laptop (takes back the entry before). They stay unless the user removes them.

## Frozen list of experiments for the first laptop, 2027-01-01 04:21

Called frozen by the user ("basically our frozen experiment list"). It replaces the lists above where they differ. Later changes only with date, reason and who decided.

| No. | Experiment | Runs | Script |
|---|---|---|---|
| 1 | Six rounds: our setup, leave-one-outs, app as shipped with newer Mesa, plain llama.cpp on graphics in the same image; app on the processor once | 227 | `bench/final2-rounds.sh` |
| 2 | Variants that failed on long texts before, new setup, two long texts | 10 | `bench/final2-failed.sh` (started by 1) |
| 3 | 15 against 20 W: our setup, both models, long tuning text, three pairs in alternating order | 12 | `bench/power-long.sh` |
| 4 | Answer quality: perplexity of the old and the new setup, both models, 15 pieces of 512 tokens of the held-out novel text, one and three tokens at a time | 8 | `bench/quality-heldout.sh` |
| 5 | MiniCPM5-15B-A2.5B, Qwen3.5-9B, Gemma 4 E4B: plain llama.cpp against our setup, same image, three short and three long texts | 36 | `bench/small.sh` |
| 6 | Turn 3 rounded out for plain and newest llama.cpp in the old container: graphics 12, processor 12 | 24 | `bench/final2-turn3.sh` |

Change after the freeze, 2027-01-01 04:28, decided by the user: experiment 6 also runs the newest llama.cpp with qwen36-iq4 on graphics on the long chat text (24 runs instead of 23), so that turn 3 has no gap. Garbage is expected, as on both other long texts.

Change after the freeze, 2027-01-01 12:38, decided by the user after plain llama.cpp hung the graphics chip in round 4: no more runs on this laptop that can freeze it and are known not to work. Taken out, 10 runs:
- plain llama.cpp with qwen36-iq4 on long texts in rounds 5 and 6 (2), and plain and newest llama.cpp with it on the long chat text in turn 3 (2);
- of experiment 2, every variant whose graphics work was cancelled on both long texts before: "minus waiting" (both models) and "minus attention fix" (qwen36-iq4) (6). Their failure is shown for the old setup only. "minus new Mesa" stays (4 runs): it stops with a memory error, without cancelled work.
So 225 + 4 + 12 + 8 + 36 + 22 runs. Also new: `bench/hang-guard.sh` stops a test after three cancelled pieces of graphics work, and it is recorded as failed. Such a run was invalid by rule before, so no valid result changes. It matters for the smaller models, where plain llama.cpp on long texts is untested.

Change after the freeze, 2027-01-01 19:43: experiment 3 stopped after 4 of 12 runs and postponed, because the 20 W limit had no effect (JOURNAL.md). The four runs are invalid.

Change after the freeze, 2027-01-01 20:41, decided by the user: the quality test is repeated on the held-out chat text (15 pieces of 512 tokens, 1 token at a time, both models, old and new build, 4 runs), last of all. Reason, seen in the results: qwen36-iq4 has a perplexity of 1.97 on the novel (Moby Dick, chapter 1), so it very likely knows it by heart, and small errors would hardly show. Both results are reported.

Kept as data: turns 1 and 2 (180 runs). Main comparison: experiment 1 only. Change against the original plan: perplexity compares the old and the new setup, not every leave-one-out.

## Inspection of the frozen list, 2027-01-01 04:33 (30 runs done)

Checked and right: in every round each leave-one-out differs from our setup in exactly the part it is named after; all versions of a model use the same file; every run so far has the planned setup, equal token counts per text, 256 written tokens, a sound reply, no cancelled work, a start at 50 to 52 C; no run is double. The builds of the quality test have the same graphics source as the images. Plain llama.cpp and our setup differ in `libggml-vulkan.so` and settings only.

Fixed: experiments 3 to 6 now start by themselves (`bench/queue.sh`, service `llm-queue`); pausing covers them, finished 15 / 20 W runs are not repeated; `bench/analyse.py` can use the "After" setup as reference for the smaller models. Nothing that is measured changed.

Limits to state in the report:
- Six runs per bar are three texts twice, not six independent texts. Conclusions hold for these texts.
- Fewer short runs than first planned (6, not 12). The same setup on the same text differs by about 1 to 2 % in writing, sometimes 3 to 6 %. Differences below about 3 to 5 % may not be provable after the correction for many comparisons.
- Leaving out the waiting made lfm25 about 5 % faster at reading short texts in turns 1 and 2. The waiting is a safety measure with a price there, not a speed-up.
- Round 1: the originals partly ran up to two hours after the other versions.
- Plain llama.cpp on the processor and the newest llama.cpp never run in our container. lfm25 writes as fast on the processor with plain llama.cpp as the graphics versions nearly do (11.6 tok/s), so that number must be shown.
- Smaller models: one run per text. Quality: old against new setup, perplexity only, one text.

- 2027-01-01 11:05, correction to the 03:37 entry and the inspection, found by the i7: not only `libggml-vulkan.so` differs between `:mesa26` and `:final2`, `libllama-server-impl.so` does too. I had not compared that file. Now all 22 files of `/opt/llama` are compared: 20 identical. In `libllama-server-impl.so` the machine code is the same in 733,890 lines except one number, the size of a file of the built-in web page (3166 against 3167 bytes); the rest is that page and its checksums, which are made anew in every build. The tests do not use the page. So the comparison stays fair.

## Checklist before the first run
- [ ] `bench/power.py` prints watts (needs the user's command after every restart; without it, stop and ask, do not run without power data)
- [ ] every setup, out of the box included, goes through `bench/serve.py`, so that speed, power and validity are logged the same way (`power` in each result line)
- [ ] plans exist for A to E, Full and every Full-minus-one, for both models, and each has passed one trial run
- [ ] `--idle 60`; held-out texts in place; nothing else running

## Analysis
- Headline: Full against each out-of-the-box setup that gives valid replies, as total speedup. Then the leave-one-out comparisons.
- Compare Full with each other setup within blocks, as a ratio, for speed and for joules per token, with a 95% bootstrap confidence interval over blocks. Paired permutation test, Holm correction over all comparisons for a model.
- Report every setup, including those that do not help. Publish raw data, scripts, versions and the random seed.
- Limits to state: one computer, two models, one system version.
