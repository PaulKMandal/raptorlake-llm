# Handover: repeat the final tests on the second laptop (i7-1370P)
For the Claude Code session on that laptop, started by its owner (GitHub: PaulKMandal). Read this, then `../ABLATION.md` (the plan and its dated changes) and the newest entries of `../JOURNAL.md`. `../LESSONS.md` lists every bug met so far.

## Goal
All 540 runs of the final tests, exactly as on the first laptop (Framework Laptop 12, i5-1334U), for a journal paper. Same plan, texts, models, images, builds, kernel and packages; only the hardware differs. Results are analysed per computer. This is a repeat, so **do not tune, improve or change any setting**, even if something looks better. Problems that need a change: write them down with date and reason before going on.

## WAIT before step 4 (since 2026-12-31 21:27)
Writing speed is being investigated on the first laptop from about 23:00 on December 31, and our setup may still change. Do steps 1 to 3, then **do not start the 540 runs** until this section is gone from `main`. Then merge `main` into `i7-1370p` and run setup.sh again.

## State of the computer
Fedora 45 Workstation on the whole internal drive, encrypted, Secure Boot on, GNOME, power mode Balanced, charger in. No updates before the setup: `packages.txt` has the exact versions of the first laptop, which were the current ones on 2026-12-31. If the repositories have moved on, get those exact builds from Fedora's Koji.

## Steps
1. `git clone https://github.com/PaulKMandal/raptorlake-llm ~/bin/raptorlake-llm`, then `git switch -c i7-1370p`. **Never push to `main`**: the first laptop pushes there every 5 minutes. Do not run `dev/autosave.sh` or `bench/final.sh` here, they belong to the first laptop.
2. `machines/setup.sh i7-1370p`. It needs sudo, so the owner runs it in a terminal. It stops once for a restart into the right kernel; run it again after that. It never ran on a fresh system before: expect to fix small things.
   - Without a second argument it builds everything from source (`rebuild.sh`) and compares with the fingerprints of the first laptop (`compare.sh`). With a folder as second argument it loads the original files made by `bundle.sh`.
   - The app's files must be identical. If a Debian package has moved on (Mesa 26.1.6-1~bpo13+1 or 25.0.7-2+deb13u1), take that version from snapshot.debian.org. `libllama-server-impl.so` differs with every build.
   - `llm-dev` needs Mesa 26.3.3-1.fc45 and GCC 16.2.1-3.fc45: it runs the plain llama.cpp setups.
   - The builds with `-march=native` may differ from the first laptop. That is what a user of llama.cpp would get; record it.
3. Look at the trial results (`results/trial-*`): no cancelled work, sensible replies, power data with `chip`. Commit.
4. Start with the command that setup.sh prints. Check that `llm-final` is active and that the first results have power data. Resume an interrupted run with `machines/run.sh i7-1370p TURN` (0 to 5). After a restart the power counters need the `chown` from step 5 of setup.sh.
5. While it runs: no builds, no downloads, no other load; look in rarely. Commit and push the branch `i7-1370p` now and then.
6. At the end: check that every setup has 12 short and 6 long results, or was skipped by the rule in `ABLATION.md`, push, tell the owner. The analysis happens later, for both computers together.

## Expected, not errors
- "A app as shipped" and "minus new Mesa" could not load `qwen36-iq4` on the first laptop. With `lfm25`, A could not load either; "minus new Mesa" managed short prompts very slowly and ran out of graphics memory on the long one (HTTP 500). Such failures are results.
- Long prompts: setups without our fixes had their work cancelled by the i915 driver after 20 seconds (`Fence expiration` in the kernel log) and replied with garbage. serve.py marks these as INVALID. Whether this happens on the faster i7 is one of the main questions, so do not work around it.
- "B app as shipped, processor" uses 14 threads here instead of 10, as the app itself would choose.

## The owner's rules
- Commits: `PaulKMandal <40133940+PaulKMandal@users.noreply.github.com>`, no Claude co-author or attribution lines, no other e-mail address anywhere. Both repositories are public: no secrets, serial numbers or private texts in them.
- Commit and push all work constantly. Do not wait for approval of tests, and do not stop because of power use.
- Fix real bugs at their source, never settle for turning a feature off. Log bugs and lessons in the repository.
- Nothing is posted to other projects (llama.cpp, Mesa, the kernel) without the owner's go-ahead.
- Pushing needs the owner's own GitHub access on that laptop, limited to this repository. Never ask for a token in the chat.
- Do not turn off Secure Boot. Do not change power limits.
