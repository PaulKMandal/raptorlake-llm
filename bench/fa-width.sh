#!/bin/bash
# fa-width.sh: attention step for 1 and 3 queries at 24,576 rows, by subgroup width, number of subgroups, and whether the width is enforced. results/29-fa-width.txt
cd "$(dirname "$0")/.." || exit 1
systemctl --user is-active -q llm-final && { echo "the final tests are running"; exit 1; }
D="podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -v $HOME/llm-work:/w"
$D localhost/llm-dev bash -c 'cmake --build /w/build/write -j 8 --target test-backend-ops >/w/build/write.log 2>&1' || { grep error ~/llm-work/build/write.log | head; exit 1; }
{ echo "### $(date)"; for s in ${SETS:-none 32,4,1 16,4,1 16,8,1 16,16,1 8,8,1 8,16,1 16,8,0 none}; do e=""; [ $s = none ] || { e="-e GGML_VK_FA_SG=${s%%/*}"; case $s in */*) e="$e -e GGML_VK_FA_BLK=${s#*/}";; esac; }
  echo "$s: $($D $e localhost/llm-dev timeout 50 /w/build/write/bin/test-backend-ops perf -b Vulkan0 -o FLASH_ATTN_EXT -p "${CASES:-n_cells=32768,kv=24576,nb=(1|3),}" 2>&1 | grep 'us/run' | sed -E 's/.*hs=([0-9]+),.*nb=([0-9]+),.*- +([0-9.]+) us.*/hs\1 nb\2 \3us;/' | paste -sd' ')"; done; } | tee -a results/29-fa-width.txt
