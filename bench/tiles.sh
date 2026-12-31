#!/bin/bash
# tiles.sh LOG|- KV ROUNDS TILE...: after the job writing LOG, times the attention step with each ROWS,SPLIT,COLS in turn ("0,0,0" = built-in rule),
# in ROUNDS interleaved rounds, with the compiler's register spills. Appends to results/tiles.txt.
cd "$(dirname "$0")/.."; log=$1 kv=$2 rounds=$3; shift 3; n=0
if [ "$log" != - ]; then until grep -q '^\[exited with code' "$log"; do sleep 5; n=$((n+5)); [ $n -lt 21600 ] || exit 1; done; fi
since=$(date +%s)
for r in $(seq 1 $rounds); do for t in "$@"; do
  echo "$(date +%H:%M:%S) kv=$kv tile=$t $(timeout 90 podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -e GGML_VK_PIPELINE_STATS=flash_attn -e GGML_VK_FA_TILE=$t \
    -v $HOME/llm-work:/w:ro localhost/llm-dev /w/build/drain/bin/test-backend-ops perf -b Vulkan0 -o FLASH_ATTN_EXT -p "hsk=256,hsv=256,nh=2,.*kv=$kv,nb=2048," 2>&1 |
    grep -oE '(SENDs|Spills|Fills|Max dispatch width): [0-9]+|[0-9.]+ us/run|[0-9.]+ [GT]FLOPS|FAIL.*|rror.*|ASSERT.*' | paste -sd' ')"
done; done | tee -a results/tiles.txt
echo "cancelled: $(journalctl -k --no-pager --since @$since | grep -c 'Fence expiration')"
