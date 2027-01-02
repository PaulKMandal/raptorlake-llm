#!/bin/bash
# quality-chat.sh [wait]: as quality-heldout.sh, on the held-out chat text and 1 token at a time only. wait: starts after the queue is finished,
# so that the steps used for writing are the ones tested. results/34-quality-chat.txt
cd "$(dirname "$0")/.." || exit 1
[ "$1" != wait ] || until grep -qx turn3-processor ~/llm-work/queue-done && ! systemctl --user is-active -q llm-queue && [ ! -e ~/llm-work/PAUSE ]; do sleep 30; done
systemctl --user is-active -q llm-final && { echo "the final tests are running"; exit 1; }
D="podman run --rm --oom-score-adj 1000 --security-opt label=disable --device /dev/dri --group-add keep-groups -v $HOME/llm-work:/w:ro -v $HOME/.local/share/webui-local/models:/models:ro -e GGML_VK_DISABLE_ASYNC=1 -e GGML_VK_MAX_IN_FLIGHT=2 localhost/llm-dev"
echo "### $(date)" | tee -a results/34-quality-chat.txt
for c in "lfm2.5/LFM2.5-24B-A2B-UD-Q4_K_XL.gguf 1" "qwen3.6-iq4/Qwen3.6-35B-A3B-UD-IQ4_XS.gguf 1"; do set -- $c; for b in app write; do
  for _ in $(seq 100); do [ "$(awk '/^MemAvailable/{print int($2/1024)}' /proc/meminfo)" -lt 20000 ] || break; sleep 3; done
  [ "$(awk '/^MemAvailable/{print int($2/1024)}' /proc/meminfo)" -ge 20000 ] || { echo "less than 20 GB free, not started"; exit 1; }
  s=$(date +%s); r=$($D timeout 2400 /w/build/$b/bin/llama-perplexity -m /models/$1 -ngl 99 --fit on -fa on -f /w/heldout/chat-long.txt -c 512 -b 512 -ub $2 --chunks 15 2>&1)
  echo "$(basename $1 .gguf), $2 at a time, $b: $(echo "$r" | grep -E '^\[1\]|Final estimate' | paste -sd' ') ($(($(date +%s)-s)) s)$(echo "$r" | grep -iE 'error|nan' | head -2)" | tee -a results/34-quality-chat.txt; done; done

MSG="Quality on the chat text" dev/autosave.sh | head -1
