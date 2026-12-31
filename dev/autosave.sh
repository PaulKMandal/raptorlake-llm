#!/bin/bash
# Commits and pushes all work: this repo, the WebUI-Local tuning branch, and changes to llama.cpp as patches.
# A systemd user timer runs it every 5 minutes. Exits with an error if anything could not be saved.
export GIT_TERMINAL_PROMPT=0
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/llm-autosave.lock"; flock -w 120 9 || exit 1
here=$(cd "$(dirname "$0")/.." && pwd); work=$HOME/llm-work; bad=0
for s in "$work"/src-*/; do
  [ -e "$s/.git" ] || continue
  n=$(basename "$s"); base=$(cat "$work/$n.base" 2>/dev/null) || continue
  git -C "$s" add -AN . && git -C "$s" diff --binary "$base" > "$work/$n.tmp" || { bad=1; continue; }
  if [ -s "$work/$n.tmp" ]; then
    mkdir -p "$here/patches"; { echo "llama.cpp base: $base"; echo; cat "$work/$n.tmp"; } > "$here/patches/$n.patch"
  fi
  rm -f "$work/$n.tmp"
done
save() { # folder, branch it must be on
  cd "$1" || return 1
  [ "$(git symbolic-ref --short HEAD)" = "$2" ] || { echo "$1 is not on $2"; return 1; }
  git add -A || return 1
  if git diff --cached | grep -qE 'github_pat_[A-Za-z0-9_]{20}|gh[pousr]_[A-Za-z0-9]{30}|hf_[A-Za-z0-9]{30}|BEGIN [A-Z ]*PRIVATE KEY'; then
    git reset -q; echo "$1: looks like a secret, not committed"; return 1
  fi
  git diff --cached --quiet || git commit -qm "${MSG:-Save work in progress: $(git diff --cached --name-only | head -3 | paste -sd' ')}" || return 1
  timeout 100 git push -q origin "HEAD:refs/heads/$2" && echo "$1: $(git rev-parse --short HEAD) pushed"
}
( save "$here" main ) || bad=1
( save "$work/webui-local" raptorlake-tuning ) || bad=1
exit $bad
