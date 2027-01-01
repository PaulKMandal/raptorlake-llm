#!/bin/bash
# claude-autostart.sh: started at login (~/.config/autostart/llm-claude.desktop, in a ptyxis window). Resumes the Claude session
# that watches the i7-1370p runs and has it schedule its hourly check again (session-only jobs die with a restart).
cd "$HOME/projects/raptorlake-llm" || exit 1
pgrep -u "$USER" -x claude >/dev/null && { echo "Claude is already running."; exec bash; }
for i in $(seq 60); do git ls-remote -q origin HEAD >/dev/null 2>&1 && break; sleep 5; done  # wait up to 5 min for the network
claude --continue --permission-mode auto "The laptop restarted and autostart resumed you ($(date '+%F %H:%M'), $(uptime -p)). Follow the owner's instructions as before. Schedule the hourly check again with CronCreate (cron '13 * * * *', prompt: the text of machines/hourly-check.md), then run it once now." \
  || claude --permission-mode auto "The laptop restarted and autostart started you fresh, because --continue failed. Read machines/i7-1370p-log.md, machines/hourly-check.md and the memory files. Schedule the hourly check with CronCreate (cron '13 * * * *', prompt: the text of machines/hourly-check.md), then run it once now."
exec bash
