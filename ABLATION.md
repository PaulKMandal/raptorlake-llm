# Plan: leave-one-out tests of the final optimizations

Requested by the user on 2026-12-31. Starts when tuning has levelled off: the last three worthwhile ideas each gained under 3%, or none are left.
Fix this plan, the code (commit and image) and the settings before the first run. Record any later change here with its reason.

## Question
How much does each optimization add to the finished setup, for each model, and does it change the answers?

## Setups compared, for each model
1. **Stock:** WebUI-Local `main` as it was, with its pinned llama.cpp. Its image cannot load these models on graphics, so also **stock + new Mesa**.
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
- Also logged: clock, temperature, memory, swap.

## Number of runs and order
- Pilot: 5 runs of Full and of Stock per model and length, to measure the spread. The pilot is not reused as data.
- Then enough runs to detect a 5% difference with 80% power after correcting for the number of comparisons; at least 10 per setup for short texts and 5 for long ones. If that takes too long, report the smallest difference we could detect instead.
- Fresh server for each run, one discarded warm-up request, prompt cache off, temperature 0, fixed seed and reply length.
- Randomized blocks: every setup once per block, in random order, so that drift hits all of them alike. Nothing else running, mains power, start only below a fixed temperature.

## Analysis
- Compare Full with each other setup within blocks, as a ratio, with a 95% bootstrap confidence interval over blocks. Paired permutation test, Holm correction over all comparisons for a model.
- Report every setup, including those that do not help. Publish raw data, scripts, versions and the random seed.
- Limits to state: one computer, two models, one system version.
