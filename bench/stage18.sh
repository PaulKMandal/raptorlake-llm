#!/bin/bash
# stage18.sh: from which context length the matmul attention pays, for small (lfm25) and large heads (qwen36-iq4)
cd "$(dirname "$0")/.." || exit 1
D="podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -v $HOME/llm-work:/w"
$D localhost/llm-dev bash -c 'cmake --build /w/build/drain -j 8 --target test-backend-ops >/w/build/drain-tests.log 2>&1' || { grep error: "$HOME/llm-work/build/drain-tests.log" | head; exit 1; }
for kv in 1024 2304 4096 8192 16384; do for e in 1 100000; do since=$(date +%s)
  timeout 170 $D -e GGML_VK_DISABLE_ASYNC=1 -e GGML_VK_DRAIN_SUBMITS=1 -e GGML_VK_FA_MATMUL_MIN=$e localhost/llm-dev /w/build/drain/bin/test-backend-ops perf -b Vulkan0 -o FLASH_ATTN_EXT -p "n_cells=32000,kv=$kv," 2>&1 |
    grep -oE 'hs=[0-9]+|kv=[0-9]+,nb=[0-9]+|[0-9.]+ us/run' | paste - - - | sed "s/^/from $e /"
  echo "from $e kv=$kv cancelled $(journalctl -k --no-pager --since @$since | grep -c 'Fence expiration')"
done; done | tee results/heads.txt
