#!/bin/bash
# decide.sh: final code of the writing fixes: build, checks, short and long tuning text against the finished setup, quality
cd "$(dirname "$0")/.." || exit 1
systemctl --user is-active -q llm-final && { echo "the final tests are running"; exit 1; }
D="podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -v $HOME/llm-work:/w"
$D localhost/llm-dev bash -c 'cmake --build /w/build/write -j 8 --target test-backend-ops llama-server llama-perplexity >/w/build/write.log 2>&1' || { grep error ~/llm-work/build/write.log | head; exit 1; }
for o in MUL_MAT MUL_MAT_ID,MOE_DOWN_SUM,MOE_GATE_UP; do echo "$(date) $o: $($D localhost/llm-dev timeout 900 /w/build/write/bin/test-backend-ops test -b Vulkan0 -o $o 2>&1 | grep -E 'tests passed|FAIL' | head -4 | cut -c1-200)" | tee -a results/30-checks.txt; done
S="--asks prose --warmup --fixed --idle 5"
bench/serve.py bench/plans/30-decide-qwen36-iq4.json --rounds 1 $S --out 30-short-qwen36-iq4 | grep -vE '^ '
for m in lfm25 qwen36-iq4; do bench/serve.py bench/plans/30-decide-$m.json --rounds 1 $S --text ~/llm-work/long.txt --out 30-long-$m | grep -vE '^ '; done
bench/quality.sh
