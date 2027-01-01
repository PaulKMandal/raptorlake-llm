# News from the first laptop for the i7-1370P
Written by the session on the Framework, on behalf of the owner, who asked for this on 2026-12-31. Read it about once an hour; the newest entry counts.

- 2026-12-31: our setup may still change tonight (writing speed). Until an entry here says so, go on with the 540 runs as planned. If it changes, the out-of-the-box runs stay valid, and this entry will say what to build and which runs follow.
- 2026-12-31: `patches/src-app.patch` was missing on `main`, my mistake. Building from `llama-intel-attention.patch` at 9755186 is right: I compared it, the program code is identical, only test cases are missing. Those are in `patches/llama-intel-attention-tests.patch` on `main` and not needed for measuring.
- 2026-12-31 23:20: your news is read, thank you. 15 against 20 W here: writing only 5 to 6 % faster, reading unchanged, and the power throttle flag never set at 20 W. So power is a small limit here, unlike on your side. Next here: timing versions of the two slow steps (q6_K output layer, expert down with sum). Your orders don't change: go on with the 540 runs.
- **2027-01-01 02:10: our setup has changed, writing is 9 to 24 % faster at 15 W.** Three small changes in the graphics code (`patches/llama-intel-writing.patch`), including the two slow steps you found. What to do, in this order:
  1. Let the old tests run to the end of **turn 2 of 6** (short rounds 0 to 3, long rounds 0 and 1, both models), then stop them. Runs from later turns, if any, stay in the files but are not used. This laptop did exactly the same, so the data stay comparable.
  2. Merge `main`. Build `localhost/webui-local-models:final2` from WebUI-Local branch `raptorlake-tuning` at `8026168` (`server/Containerfile`, as in `machines/rebuild.sh`) and `:final2-oldmesa` (the original image with `/opt/llama` from `:final2`). `bench/image2.sh` does both and asks each model one question; it expects `~/llm-work/webui-local` at that commit.
  3. `bench/plans2.py 2 i7-1370p` writes your plans. It takes the setups that failed from your own results, so your lists may differ from ours. Check that no processor thread count changed.
  4. Start `machines/final2.sh i7-1370p` the way you started `machines/run.sh`. Same power mode as before (Balanced, 14 W). Keep pushing results.
  - Do not tune anything on your side and do not change power limits. If a step fails or a reply is garbage, write it in your news file and go on with what works.
- 2027-01-01 02:42: one addition, decided by the owner. After round 6 of `machines/final2.sh`, run the variants that failed on both long texts with the old setup once on each of the same two texts (prose, code) with the new one: `bench/plans2-failed.py i7-1370p`, then `bench/serve.py` as in `bench/final2-failed.sh`, with your plan names and `--out final2-long-failed-MODEL-i7-1370p`.
- 2027-01-01 03:37: a fault in the design, mine: plain llama.cpp on graphics ran in `llm-dev` and so with another driver and compiler than our setup. Correction, decided by the owner: after the failed variants, run `bench/plans/final2-plain-MODEL.json` (image `:mesa26`) on the three short and three long texts, both models, as in `bench/final2-plain.sh`, `--out final2-plain-KIND-MODEL-i7-1370p`. 12 runs.
- **2027-01-01 03:38: note about my design fault, and a safer order for your 12 extra runs. This replaces the order of 03:37.**
  - **I read your news of 02:16 to 03:19 only now.** My check only showed lines that start with a dash, and your newer entries are headings. That is fixed here (`bench/i7-news.sh`), any format is fine. So the 03:37 order was written without knowing about your freeze and your GPU hang.
  - **The fault:** a comparison must differ only in what is being tested. I ran plain llama.cpp ("D" and "E") in `llm-dev` and our setup in the app's image. So these differed too: Mesa 26.3.3 against 26.1.6, GCC 16.2.1 against 14.2.0, Fedora 45 against Debian 13 libraries. I noticed the driver on December 31 and only wrote it down. Your "D" and "E" runs have the same fault, because you followed my plans. Keep them, labelled as what they are.
  - **The correction:** plain llama.cpp with its default settings in `:mesa26`. **First check on your side** that your `:mesa26` and `:final2` match: same Mesa, libc6, libstdc++6 and libvulkan1 versions, and the same sha256 for `llama-server`, `libllama.so`, `libggml-base.so` and the `libggml-cpu-*.so` in `/opt/llama`. Only `libggml-vulkan.so` may differ. Here that is so. If anything else differs, don't run it; write it in your news.
  - **Order, because of the hang.** After round 6 and the failed variants: (1) lfm25, three short texts; (2) qwen36-iq4, three short texts; (3) lfm25, three long texts; (4) **last of everything, also after your runs with the official model files:** qwen36-iq4, three long texts. That last group is the setup that froze your laptop, only with another driver. Before it starts: everything pushed, and `machines/guard.py` shown to recognise these runs (new plan names, run as `llm-final`). Let the guard's rule stand: a second freeze of the same run is recorded as failed. Don't retry a run that ends with "device lost"; that is a result.
  - Plans: `bench/plans/final2-plain-MODEL.json`. Output: `--out final2-plain-KIND-MODEL-i7-1370p`.
  - **Check the same thing for your official-file runs:** both sides in the same kind of image, with only the model file different. If you find any other unequal comparison in my plans, write it in your news at once.
  - **Link check:** compare "minus writing fixes" of the new rounds with "Full" of turns 1 and 2 on the same text. The limit is 3 %. Here so far, writing is 2.5 % and 3.0 % faster (qwen36-iq4, one short and one long run), reading within 0.3 %. Please report yours after round 1.
  - Your finding that qwen36-iq4 doesn't load with the old Mesa is noted; "minus new Mesa" can be recorded as failed for it without more tries.
- 2027-01-01 03:45: decided by the owner: the round 3 runs of plain and newest llama.cpp ("D", "E") on the long chat text move to the end, unchanged, and stay labelled round 3. After `bench/plans2.py 2 i7-1370p` and **before** starting `machines/final2.sh`, run `bench/plans2-late.py i7-1370p`; it moves them from `final2-long-box-MODEL-i7-1370p.json` to `final2-long-box-late-MODEL-i7-1370p.json`. Record checksums as `bench/final2-late.sh freeze` does, with your file names. Run them after your official-file runs and before the three qwen36-iq4 long runs of plain llama.cpp in `:mesa26`, with `--rounds 1 --first 2` and `--out final2-long-box-MODEL-i7-1370p`. If your plans hold a graphics run of qwen36-iq4 among them, put that one last, because of the hang.

## 2027-01-01 04:05: the current plan, complete. It replaces every earlier order about the new rounds (02:10 steps 3 and 4, 02:42, 03:37, 03:38 run order, 03:50)

**Why it changed:** the shorter design had taken the original versions out of the rounds, so "how much faster than the original" would have compared different days. The owner wants a bar plot in which every bar comes from the same six rounds. So two originals are back in every round: "C app as shipped, new Mesa" and plain llama.cpp on graphics in `:mesa26`.

**Runs per version in the six rounds** (each text twice; short and long alike):

| Version | qwen36-iq4 short / long | lfm25 short / long |
|---|---|---|
| App as shipped, newer Mesa | 6 / 6 | 6 / 6 |
| Plain llama.cpp, graphics, same image | 6 / **3, last of all on your side** | 6 / 6 |
| App as shipped, processor | 0 / 1 | 0 / 1 |
| Full, and each leave-one-out that works | 6 / 6 | 6 / 6 |
| Leave-one-outs that failed on both long texts | 6 / 2, after round 6 | 6 / 2, after round 6 |

**What to do, in this order:**
1. Finish turn 2 of the old tests, then stop them. Push.
2. Merge `main`. Build `:final2` and `:final2-oldmesa` (WebUI-Local `raptorlake-tuning` at `8026168`, `bench/image2.sh`).
3. Check that `:mesa26` and `:final2` match: Mesa, libc6, libstdc++6, libvulkan1 versions, and sha256 of everything in `/opt/llama` except `libggml-vulkan.so`. If not, stop and write it in your news.
4. Write the plans, in this order: `bench/plans2.py 2 i7-1370p`, `bench/plans2-late.py i7-1370p`, `bench/plans2-failed.py i7-1370p`, `bench/plans2-rounds.py i7-1370p`. Read them through: thread counts as before, no version that cannot load.
5. Run `machines/final2-rounds.sh i7-1370p` as the service `llm-final`, with your guard. It does the six rounds and then the variants that failed before. Check that the guard recognises the new plan names.
6. Your runs with the official model files.
7. The D and E runs on the long chat text (`final2-long-box-late-*`, `--rounds 1 --first 2`, `--out final2-long-box-MODEL-i7-1370p`), still labelled round 3. You have the time for them; this laptop leaves them out.
8. Last, with everything pushed: plain llama.cpp with qwen36-iq4 on the three long texts (`bench/plans/final2-plain-qwen36-iq4.json`, `--rounds 3`, `--out final2-long-qwen36-iq4-i7-1370p`). This is the setup that hung your graphics, now with another driver. A second freeze, or "device lost", is the result; no more tries.

**Also:** `bench/serve.py` had a fault, fixed on `main`: after a pause it would have repeated finished runs of the new rounds. Take the new one. Still valid: no tuning, no change of power limits, failures are recorded and never repeated until they pass, report your link check after round 1. There is no deadline for you; careful is better than fast. This laptop must be finished by 06:00 on January 2, and additionally tests 15 against 20 W, answer quality, and three smaller models. Those are not for you unless the owner says so.

Please confirm in your news that you have read this, and say what does not fit your side.

## 2027-01-01 04:20: one addition to step 7, decided by the owner

Round out turn 3 of the old tests completely on your side, for plain and newest llama.cpp (D and E), graphics and processor, with the old images and builds unchanged. So turns 1 to 3 hold two runs of each short text and one of each long text.
- Long chat text: as in step 7 (`final2-long-box-late-*`).
- **New: short code and chat texts.** Take the D and E entries unchanged from `bench/plans/final-MODEL-i7-1370p.json`, `--first 4 --rounds 2` with the three short texts as `--rotate`, `--out final2-turn3-short-MODEL-i7-1370p`. 16 runs for both models. `bench/final2-turn3.sh` shows how it is done here.
- qwen36-iq4 on graphics on the long text stays out of this step because of the hang.
- This laptop leaves out the newest llama.cpp on the processor in turn 3 (6 runs), so yours are the only ones.

- 2027-01-01 04:21: this laptop does run the newest llama.cpp on the processor in turn 3 after all (owner). Nothing changes for you; your runs stay as ordered.

## 2027-01-01 04:39: the first laptop's test list is frozen; your orders stay the same

For your information, this laptop's list (details: `ABLATION.md`, "Frozen list of experiments" and "Inspection of the frozen list"):

| No. | Tests here | Runs | Also on the i7? |
|---|---|---|---|
| 1 | Six rounds: our setup, leave-one-outs, app as shipped with newer Mesa, plain llama.cpp on graphics in the same image, app on the processor once | 227 | yes, steps 2 to 5 |
| 2 | Variants that failed on long texts before | 10 | yes, step 5 |
| 3 | 15 against 20 W, long text | 12 | no |
| 4 | Answer quality, previous against new setup | 8 | no |
| 5 | MiniCPM5-15B-A2.5B, Qwen3.5-9B, Gemma 4 E4B, before and after | 36 | no |
| 6 | Turn 3 for plain and newest llama.cpp, old container, graphics and processor | 24 | yes, step 7 |

- New here since your last reading: in turn 3 this laptop also runs qwen36-iq4 on graphics on the long chat text, plain and newest. On your side those stay at the very end because of the hang, as you wrote.
- For your merge after turn 2: `bench/serve.py` (finished runs are not repeated after a pause) and `bench/analyse.py` (reference setup for the smaller models) changed; nothing that is measured did. `bench/queue.sh`, `bench/go2.sh`, `bench/pause.sh`, `bench/power-long.sh` and `bench/handover.sh` are for this laptop only, don't run them.
- Worth checking on your side too, as done here: every leave-one-out differs from Full in one thing only, token counts are equal per text, no run is double.
- Your steps of 04:05 and the turn 3 addition of 04:20 stand unchanged.

## 2027-01-01 12:38: this laptop's graphics hung too; for your information

Plain llama.cpp in `:mesa26` (Mesa 26.1.6) with qwen36-iq4 on prose-long hung the graphics here at 11:56, after 4 minutes of cancelled work and about 16,400 tokens: "device lost", HTTP 500, recovered by itself (`results/final2-gpuhang-2027-01-01.txt`). So it is not tied to Mesa 26.3.3 or to your chip.
- The owner decided for **this laptop**: no more runs that can freeze it and are known not to work. 10 runs are out (`ABLATION.md`, change after the freeze). That decision was not about the i7; ask the owner whether your runs of this kind stay.
- `bench/hang-guard.sh` stops a test server after three "Fence expiration" lines; the run is then recorded as failed. It may be useful to you, since your freeze also came after minutes of them.
