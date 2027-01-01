#!/bin/bash
# final2-late.sh freeze|run: the six round 3 runs of plain and newest llama.cpp on the long chat text, moved to the very end (ABLATION.md).
# freeze: records checksums of programs, container, models, text and plans. run: refuses if any of them changed; results go to the round 3 file as round 3.
cd "$(dirname "$0")/.." || exit 1
F=results/final2-late-frozen.txt
list(){ podman image inspect -f 'localhost/llm-dev {{.Id}}' localhost/llm-dev; for b in gcc-pin newest; do (cd ~/llm-work/build/$b/bin && find . -maxdepth 1 -type f \( -name llama-server -o -name '*.so*' \) | sort | xargs sha256sum | sed "s|\./|$b/|"); done
  sha256sum bench/plans/final2-long-box-late-qwen36-iq4.json bench/plans/final2-long-box-late-lfm25.json; (cd ~/llm-work/heldout && sha256sum chat-long.txt); (cd ~/.local/share/webui-local/models && stat -c '%n %s %Y' qwen3.6-iq4/*.gguf lfm2.5/*.gguf); }
case $1 in
freeze) [ ! -e $F ] || { echo "already frozen"; exit 1; }; list >$F; wc -l $F;;
check) list | diff $F - >/dev/null && echo "nothing changed since the freeze" || { echo "CHANGED SINCE THE FREEZE"; exit 1; };;
run) systemctl --user is-active -q llm-final && { echo "other tests are running"; exit 1; }
  [ "$(cat /sys/class/powercap/intel-rapl-mmio:0/constraint_0_power_limit_uw)" = 15000000 ] || { echo "limit is not 15 W"; exit 1; }
  list | diff $F - || { echo "CHANGED SINCE THE FREEZE, not started"; exit 1; }
  H=$HOME/llm-work/heldout; for m in qwen36-iq4 lfm25; do
    bench/serve.py bench/plans/final2-long-box-late-$m.json --rounds 1 --first 2 --asks prose --warmup --fixed --idle 20 --rotate "$H/prose-long.txt,$H/code-long.txt,$H/chat-long.txt" --out final2-long-box-$m; done
  MSG="Round 3 runs that were moved to the end" dev/autosave.sh | head -1;;
*) echo "freeze or run"; exit 1;; esac
