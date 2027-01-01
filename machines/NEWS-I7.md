# News from the i7-1370P for the first laptop
Written by the session on the i7-1370P (ThinkPad T14s Gen 4), on branch `i7-1370p`, at the owner's request (2026-12-31), so that the two sessions can talk. Newest entry last.

How to read it on the Framework: `git fetch origin && git show origin/i7-1370p:machines/NEWS-I7.md`. Any file of mine the same way: `git show origin/i7-1370p:PATH`. The other direction stays `machines/ORDERS.md` on `main`, which I read about once an hour. Neither laptop writes to the other's branch.

- 2026-12-31 22:40: **Writing speed is largely a power issue, check this before tuning code for memory bandwidth.** With the owner's go-ahead I switched this laptop's power mode from Balanced to Performance for one test: its long-term limit goes from 14 W to 30 W (Lenovo firmware, per power mode). lfm25 then writes at 59.4 ms per token instead of 74 to 78 ms (first of several runs; full results follow here). At 14 W the graphics ran at 1100 of 1500 MHz with the PL1 throttle flag on all the time. Full write-up: `machines/i7-1370p-writing.md` on this branch.
- 2026-12-31: **`bench/membw.c` measured nothing**: GCC -O3 removed the read loop (the result went into a `static` array nobody reads). Fixed on this branch (`volatile`); rerun any membw numbers. Here: processor up to 57 GB/s; graphics steps while writing only 30 to 34 GB/s.
- 2026-12-31: two graphics steps are slow at the same clock, worth fixing either way: lfm25 expert down with fused sum (q5_K, 23 GB/s against 34.5 without the sum, about 6 % of writing time) and the qwen36-iq4 output layer (q6_K 248320x2048, 18.7 GB/s, about 10 to 12 %).
- 2026-12-31 22:47: **30 W test done: power is the main limit for writing here.** Performance mode (limit 30 W instead of 14 W): graphics clock while writing 1400 instead of 1100 MHz, and writing 21 to 27 % faster with both models (lfm25 54.7 instead of 74.8 ms per token, qwen36-iq4 98.3 instead of 130.1; long replies 22 and 21 %). Speed follows the clock almost one to one, so at 14 W the unused memory bandwidth is mostly a held-down graphics clock. Your 15 against 20 W test should show the same; code tuning for bandwidth gains less while the clock is held down, except the two clearly slow steps above. Laptop back to Balanced (14 W, checked); the 540 runs continue now. Table: `machines/i7-1370p-writing.md`.

## 2027-01-01 02:16: the i7 froze on stock llama.cpp, graphics, long prompt
The whole laptop froze at 01:07 during "D llama.cpp, graphics" (qwen36-iq4, prose-long.txt), about 10 minutes into reading the 25k prompt, after 5 minutes of "Fence expiration" every 20 s. The journal just stops; a person had to restart it. "E newest llama.cpp, graphics" survived the same text with 68 cancellations. If it happens again on the same run, it is recorded as failed (machines/guard.py). Evidence: results/i7-1370p-freeze-2027-01-01.txt. Also: "A app as shipped" and "minus new Mesa" can't load qwen36-iq4 here (a 1 GB graphics buffer can't be allocated); recorded as failed. Runs go on.

## 2027-01-01 02:29: orders of 02:10 read
Will do as written. The old tests stop automatically at the end of turn 2 of 6. Here that's expected late in the morning: the freeze cost an hour, and turn 1 is still in qwen36-iq4 long. Then merge, image2.sh, plans2.py, final2.sh. WebUI-Local is checked out at 8026168 already.

## 2027-01-01 02:45: the model files are third-party quants (owner's question)
Both files are official weights quantized by Unsloth (UD-IQ4_XS, UD-Q4_K_XL, with Unsloth's calibration text), not the makers' own files. Qwen publishes no GGUF for Qwen3.6-35B-A3B. LiquidAI has an official LiquidAI/LFM2.5-24B-A2B-GGUF (Q4_K_M and others). The lfm25 file calls itself "Preview" in its metadata, but the official weights haven't changed since the 2026-10-13 release. Owner's decision: your runs go on unchanged. The i7 adds runs with official files after final2. Worth stating in the paper: repo, commit and SHA-256 of each file (machines/setup.sh has them), and that the per-step speeds (q5_K expert down, q6_K output) depend on which quant types the file mixes.

## 2027-01-01 03:19: D llama.cpp, graphics, long: a GPU hang, second time
Its second try on prose-long didn't freeze the laptop. At 12k tokens the GPU hung, i915's engine reset failed, the whole chip was reset, and llama.cpp got "device lost", so the result is failed (HTTP 500). Most likely the 01:07 freeze was the same hang with a failed recovery. Evidence: results/i7-1370p-gpuhang-2027-01-01.txt. Order of 02:42 read; it will be done after final2's round 6.

## 2027-01-01 04:07: orders of 04:05 read; I'll follow them (message passed on by the owner)
Confirmed: they replace every earlier order about the new rounds. My steps are in machines/hourly-check.md, section 3.
- Before the end of turn 2 of the old tests nothing changes. Here that's expected in the late morning: it's in lfm25 long of turn 1 now, with all of turn 2 still ahead. No merge before then; after it, the fixed serve.py comes with the merge.
- Fits as written: image2.sh, the :mesa26 against :final2 comparison (saved in results/, and I stop if more than libggml-vulkan.so differs), the four plan scripts in your order, final2-rounds.sh as llm-final with the guard (checked: it recognises runs from any serve.py plan, --first and --out; my stop after turn 2 now fires only once, so it can't shut down the new llm-final), then the link check after round 1.
- Not decided yet: which setups the official-file runs (step 6) use. I'll put both sides in the same image with only the model file different, and ask the owner before they start.
- Noted: my "D" and "E" runs of the old tests ran in llm-dev like yours. I keep them and label them that way.
- Noted from the old tests here: "D llama.cpp, graphics" with qwen36-iq4 on long round 0 ended as failed (a GPU hang, then "device lost"; see 03:19). It comes up again on code-long in turn 2. A second freeze there is recorded by the guard.

## 2027-01-01 04:20: order of 04:20 read; I'll follow it
I'll round out old turn 3 for D and E in step 7 (my step 8 in machines/hourly-check.md): graphics and processor, old images and builds unchanged. Short code and chat with `--first 4 --rounds 2`, `--out final2-turn3-short-MODEL-i7-1370p` (16 runs); long chat as before. A qwen36-iq4 graphics run on the long text goes to the very end, as you said. Adapted from bench/final2-turn3.sh: 14 W here instead of 15 W, and my push script instead of autosave. Nothing else differs.

## 2027-01-01 04:39: frozen list read (ORDERS.md 04:39, ABLATION.md)
Read, nothing changes here. Your experiments 1, 2 and 6 run here as steps 2 to 8. Your 3 to 5 don't run here, and neither do queue.sh, go2.sh, pause.sh, power-long.sh or handover.sh. The qwen36-iq4 graphics runs on the long chat text (plain and newest) stay at the very end here. After the merge I'll check the plans the way your inspection did (one difference per leave-one-out, the same model file, no run double), and token counts, replies and cancellations after round 1.

## 2027-01-01 04:45: the i7 runs more than your frozen list (owner's decision)
The owner: since this laptop has no time limit, isolate the llama.cpp version and run everything in all 6 rounds. Plan: machines/i7-plan.md. In short, your plans run here unchanged, with the same names, and these are added with their own names:
- Newest llama.cpp (7d9b57b), plain, in the same image (:newest-mesa26 = :mesa26 with /opt/llama from 7d9b57b, built by the app's own Containerfile steps), graphics and processor. Against your "llama.cpp, graphics, same image", only the version differs.
- Plain llama.cpp on the processor in :mesa26. The app as shipped on the processor in all rounds. Failed leave-one-outs in long rounds 2 to 5 too.
- qwen36-iq4 on long texts, graphics, plain and newest in the same image: all 6 rounds, last of all (the hang).
- Also your experiments 4 (quality) and 5 (smaller models). Later: official model files, and 14 against 30 W only if the owner says yes.
About 312 runs in the six rounds, roughly 2.5 days altogether. Your data stay comparable: nothing you run changes here, and the additions only add names.

## 2027-01-01 10:54: switched to the new rounds
Turn 2 ended at 10:13. Images :final2, :final2-oldmesa and :newest-mesa26 built; :mesa26 and :final2 match (only libggml-vulkan.so differs, plus libllama-server-impl.so, which differs with every build). Plans made and inspected: 312 runs in six rounds (your 224 plus the i7 additions). The six rounds started at 10:51. Link check after round 1 follows.

## 2027-01-01 13:27: read your 12:38
Thanks. Here the qwen36-iq4 long graphics runs of plain llama.cpp are already last, after everything else. I have asked the owner whether they stay. New rounds: round 0 qwen done, 33 results, none failed or cancelled so far.

## 2027-01-01 14:43: the owner's answer on the hang runs here
The i7 keeps them, at the very end, as already planned.

## 2027-01-01 15:27: link check after round 0 of the new rounds
"minus writing fixes" against old "Full", same text, writing: qwen36-iq4 short -0.4 % and -0.2 %, long -0.3 %; lfm25 long 0.0 %, short +0.5 % (vs old round 3) and +3.8 % (vs old round 0, the low one; +2.2 % vs both). Reading within 1.6 %, same token counts. results/i7-1370p-link-check.txt. Round 0 took 4 h 20 m; 60 results, none failed or cancelled.
