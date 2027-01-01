# Test plan for the i7-1370P after the old tests (from 2027-01-01)

The owner, 2027-01-01 ~04:45: "Adjust our experiments as necessary to match, bearing in mind we don't have the same time limits, so we can actually isolate the llama.cpp version and run everything across all 6 turns."

So this laptop runs the first laptop's frozen list (ABLATION.md; ORDERS.md 04:05, 04:20, 04:39) in the same rounds and with the same plan names, and adds what that laptop had no time for. Each addition is a setup of its own with its own name, in the same results files, so the first laptop's comparisons can be taken from here unchanged.

## What's added, and why

| Addition | Why |
|---|---|
| **Newest llama.cpp (7d9b57b), plain, in the same image** (`:newest-mesa26`: `:mesa26` with `/opt/llama` built from 7d9b57b by the app's own Containerfile steps: Debian 13, GCC 14, same cmake flags), graphics and processor, all 6 rounds | Isolates the llama.cpp version. Against "llama.cpp, graphics, same image" (5f73971 in `:mesa26`), only the version differs: same driver, same compiler, same libraries. The old "E" ran in `llm-dev` (Fedora, GCC 16, other Mesa), so it mixed version and environment. |
| **Plain llama.cpp (5f73971) on the processor, same image**, all 6 rounds | The processor counterpart of the above. ABLATION.md asks for plain llama.cpp on the processor to be shown. Until now it ran only in `llm-dev` ("D, processor"). |
| **App as shipped on the processor** ("B") in all 6 rounds, short and long | The first laptop runs it once. |
| **Plain llama.cpp with qwen36-iq4 on long texts, same image**, all 6 rounds (not 3) | Same count as every other bar. It hung this laptop's graphics, so it runs in a block at the very end (see "Order"). |
| **Newest llama.cpp with qwen36-iq4 on long texts, graphics, same image**, all 6 rounds | Same reason and the same risk, so it goes in the same last block. |
| **Leave-one-outs that failed on both long texts**: long rounds 2 to 5 as well (the first laptop: rounds 0 and 1) | Six per bar like the rest. A failure is recorded as it happens and never repeated until it passes. |
| **Old D and E in `llm-dev`**, turn 3 rounded out (ORDERS.md 04:20) | As ordered. Together with the same-image runs, they show how much the environment alone changes, at the same version. |
| **Answer quality** (the first laptop's experiment 4, 8 runs) and **smaller models** (experiment 5, 36 runs) | "Run everything". Quality needs the `write` build in `llm-dev`; the smaller models need their files (pinned as on the first laptop). Both happen after the rounds, when nothing is being measured. |
| **Official model files** (LiquidAI's own Q4_K_M; Qwen Q4_K_M made by us from the official BF16 with llama.cpp, MTP layers kept, no calibration) | Reviewer question about third-party quants (log 02:45). **Owner's decision: 4 setups, 6 rounds**, short and long: Full, app as shipped with newer Mesa, plain and newest llama.cpp on graphics in the same image. Only the model file differs from the main rounds (machines/official-plans-i7.py). qwen36-iq4 plain and newest on long texts go into the last block. |
| **Power**: 14 W (Balanced) against 30 W (Performance), long text, our setup | The i7 counterpart of the first laptop's 15 against 20 W. **Approved by the owner.** machines/power-i7.sh: three pairs in alternating order, both models, long tuning text. It switches the power mode as GNOME does, which also changes the processor's energy preference, not only the limit (the first laptop changes only the limit). Always back to Balanced afterwards. |

| **Speed against power limit** (owner, 2027-01-01): 5, 10, 14, 15, 20, 25, 30 W, then 35 and 40 W if the chip accepts the value | A plot of tokens per second (reading and writing) against power. machines/power-sweep-i7.sh: our setup, both models, long tuning text, 3 repeats, each in a new random order of levels. Balanced mode stays on, and only the long-term limit changes, as on the first laptop. The real limit is recorded twice a second; always back to 14 W afterwards. About 54 runs, roughly 8 to 10 hours. The 14/30 W power-mode test stays as well. |

## Order (as llm-final, with guard.py and the heartbeat)
1. Old tests to the end of turn 2, then stop (machines/stop-after-turn2.sh).
2. Merge main; `bench/image2.sh`; build `:newest-mesa26` (machines/newest-image.sh); image checks: `:mesa26` against `:final2` (only libggml-vulkan.so may differ), and `:newest-mesa26` against `:mesa26` (same Mesa and libraries, same compiler in `llama-server --version`).
3. Plans: the first laptop's four scripts in its order, then `machines/plans-i7.py` (adds the setups above to the round plans and writes the later plans). Check them as in 4b of machines/hourly-check.md.
4. `machines/final2-rounds.sh i7-1370p`: six rounds, then long failed variants, rounds 0 and 1.
5. `machines/after-rounds-i7.sh`: long failed variants, rounds 2 to 5; old turn 3 for D and E (short; long chat without qwen36-iq4 graphics); quality; smaller models; official files; power (14 against 30 W); speed against power limit (the sweep); at the end, everything pushed: the hang block (qwen36-iq4, long, graphics: plain and newest in the same image, rounds 0 to 5; old D and E on the long chat text).

## Time, from the old tests here (median run with overhead)
Short runs take 2 to 3 minutes, long graphics runs 7 to 9, long processor runs 15 (lfm25) to 22 (qwen36-iq4).
- Six rounds with the additions: about 6 to 7 hours a round, **about 40 hours**. Long processor runs take about a third of that.
- The rest, in step 5: about 20 hours.
- Altogether about 2.5 days from the switch (expected in the late morning of January 1), so about January 4.
- If it has to be shorter, processor runs on long texts in rounds 3 to 5 save the most (about 6 hours).
