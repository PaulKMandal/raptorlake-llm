#!/bin/bash
# stage15.sh LOG: after the job that writes LOG, builds src-drain, checks the folded matmul attention, times it against the old shader
cd "$(dirname "$0")/.." || exit 1
n=0; until grep -q '^\[exited with code' "$1"; do sleep 3; n=$((n+3)); [ $n -lt 5400 ] || exit 1; done
D="podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -v $HOME/llm-work:/w"; B=/w/build/drain/bin/test-backend-ops
$D localhost/llm-dev bash -c 'cmake --build /w/build/drain -j 8 --target test-backend-ops llama-server >/w/build/drain-tests.log 2>&1' || { grep error "$HOME/llm-work/build/drain-tests.log" | head; exit 1; }
timeout 240 $D -e GGML_VK_FA_MATMUL_MIN=1 localhost/llm-dev $B test -b Vulkan0 -o FLASH_ATTN_EXT -p 'n_cells=20000,|kv=(512|1024),nb=(1|3|32|75),mask=1.*f16' 2>&1 | grep -E 'FAIL|tests passed' | cut -c1-220 | tail -5
for e in ${FROM:-1 100000}; do echo "== new code from $e queries"
  timeout 150 $D -e GGML_VK_FA_MATMUL_MIN=$e localhost/llm-dev $B perf -b Vulkan0 -o FLASH_ATTN_EXT -p 'n_cells=32768,kv=(2048|24576),nb=(1|3|8|16),' 2>&1 | grep -oE 'hs=[0-9]+|kv=[0-9]+,nb=[0-9]+|[0-9.]+ us/run' | paste - - -
done | tee results/fold-${TAG:-1}.txt
