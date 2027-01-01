# Hourly check for the i7-1370p (the prompt of Claude's hourly job; machines/claude-autostart.sh has it scheduled again after a restart)
Owner's instructions of 2026-12-31 ~22:00 apply; stop only for things that truly need the owner.
1. `git fetch origin` and read the newest entry of `git show origin/main:machines/ORDERS.md`. The 2027-01-01 02:10 orders apply unless a newer entry changes them.
2. Health: `systemctl --user is-active llm-final llm-limit llm-push.timer llm-guard.timer` (llm-final2 after the switch). Check `uptime` and `journalctl --list-boots | tail -2` for a new restart; after one, read guard's entry in machines/i7-1370p-log.md, post it to machines/NEWS-I7.md, and make sure the runs came back. Also check that ~/llm-work/running.json is fresh, `bench/power.py 2` reads, suspend.target is masked, results/i7-1370p-limit.csv shows 14 W balanced, and new results carry power data.
3. Switch: while results/final-i7-1370p.log lacks "turn 2 of 6, lfm25 done", the old runs go on (llm-final; start it if it's inactive). Once that line is there, machines/stop-after-turn2.sh has stopped and disabled llm-final (make sure). Then:
   - commit and push; `git merge origin/main`;
   - `bench/image2.sh` (~/llm-work/webui-local at 8026168); check that both models answer sensibly with cancelled 0;
   - `bench/plans2.py 2 i7-1370p`; check that no processor thread count (-t) changed against bench/plans/final-*-i7-1370p.json;
   - create ~/.config/systemd/user/llm-final2.service like llm-final.service (ExecStartPre guard.py boot, ExecStart machines/final2.sh i7-1370p 0); enable and start it.
   After round 6 of final2.sh (ORDERS.md 02:42): `bench/plans2-failed.py i7-1370p`, then `bench/serve.py` as in `bench/final2-failed.sh`, with this laptop's plan names and `--out final2-long-failed-MODEL-i7-1370p`; as a unit like llm-final2. Then the official-weights runs (log 02:45) wait for the owner's choice of setups.
   Log each step in machines/i7-1370p-log.md and post to machines/NEWS-I7.md. If a step fails, note it in the news and go on with what works. Never change power limits or tune.
4. Commit and push to i7-1370p (never main).
