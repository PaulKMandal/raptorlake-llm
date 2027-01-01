#!/bin/bash
# fa-default.sh: build, then the new attention setting for writing against the old one, and all f16 attention checks. results/29-fa-width.txt
cd "$(dirname "$0")/.." || exit 1
systemctl --user is-active -q llm-final && { echo "the final tests are running"; exit 1; }
D="podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -v $HOME/llm-work:/w"
$D localhost/llm-dev bash -c 'cmake --build /w/build/write -j 8 --target test-backend-ops llama-server llama-perplexity >/w/build/write.log 2>&1' || { grep error ~/llm-work/build/write.log | head; exit 1; }
{ echo "### $(date) new default against old, hs256"; for e in A=1 GGML_VK_DISABLE_FA_WIDE=1; do
  echo "$e: $($D -e $e localhost/llm-dev timeout 90 /w/build/write/bin/test-backend-ops perf -b Vulkan0 -o FLASH_ATTN_EXT -p "hs=256,.*n_cells=32768,kv=(4096|24576),nb=(1|2|3|4)," 2>&1 | grep 'us/run' | sed -E 's/.*kv=([0-9]+),nb=([0-9]+),.*- +([0-9.]+) us.*/kv\1 nb\2 \3us;/' | paste -sd' ')"; done
  echo "checks: $($D localhost/llm-dev timeout 500 /w/build/write/bin/test-backend-ops test -b Vulkan0 -o FLASH_ATTN_EXT -p "${CHECK:-hs=256|hsk=256}" 2>&1 | grep -E 'tests passed|FAIL' | head -5 | cut -c1-200)"; } | tee -a results/29-fa-width.txt
