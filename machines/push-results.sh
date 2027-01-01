#!/bin/bash
# Commits and pushes this laptop's results on branch i7-1370p. Light: a git commit of a few small files.
cd "$HOME/projects/raptorlake-llm" || exit 1
[ "$(git branch --show-current)" = i7-1370p ] || exit 1
git add results/*i7-1370p* 2>/dev/null
git diff --cached --quiet || git commit -qm "i7-1370p: results $(date '+%Y-%m-%d %H:%M')"
git push -q origin i7-1370p
