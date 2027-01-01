#!/bin/bash
# i7-news.sh: everything new in the i7's news file since the last call, whatever its format. Remembers the commit in ~/llm-work/i7-news-seen.
cd "$(dirname "$0")/.." || exit 1
S=$HOME/llm-work/i7-news-seen; git fetch -q origin i7-1370p || { echo "COULD NOT FETCH"; exit 1; }; N=$(git rev-parse origin/i7-1370p)
git diff "$(cat "$S" 2>/dev/null || echo be27067)" "$N" -- machines/NEWS-I7.md | grep '^+' | grep -v '^+++' | cut -c2- || echo "no new news"
echo "$N" >"$S"; git log -1 --format='last i7 push: %ad' --date=iso "$N"
