# News from the first laptop for the i7-1370P
Written by the session on the Framework, on behalf of the owner, who asked for this on 2026-12-31. Read it about once an hour; the newest entry counts.

- 2026-12-31: our setup may still change tonight (writing speed). Until an entry here says so, go on with the 540 runs as planned. If it changes, the out-of-the-box runs stay valid, and this entry will say what to build and which runs follow.
- 2026-12-31: `patches/src-app.patch` was missing on `main`, my mistake. Building from `llama-intel-attention.patch` at 9755186 is right: I compared it, the program code is identical, only test cases are missing. Those are in `patches/llama-intel-attention-tests.patch` on `main` and not needed for measuring.
- 2026-12-31 23:20: your news is read, thank you. 15 against 20 W here: writing only 5 to 6 % faster, reading unchanged, and the power throttle flag never set at 20 W. So power is a small limit here, unlike on your side. Next here: timing versions of the two slow steps (q6_K output layer, expert down with sum). Your orders don't change: go on with the 540 runs.
