#!/bin/bash
# stage16.sh LOG: waits for the benchmark that writes LOG, builds src-app, checks flash attention, then tests
# the packed heads on 24,000 and 2,200 tokens. Stops at the first wrong answer.
cd "$(dirname "$0")/.." || exit 1
n=0; until grep -q '^\[exited with code' "$1"; do sleep 5; n=$((n+5)); [ $n -lt 5400 ] || { echo "the benchmark did not end"; exit 1; }; done
D="podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -v $HOME/llm-work:/w"
$D localhost/llm-dev bash -c 'cmake -S /w/src-app -B /w/build/app -G Ninja -DCMAKE_BUILD_TYPE=Release -DGGML_VULKAN=ON >/w/build/app.log 2>&1 &&
  cmake --build /w/build/app -j 8 --target test-backend-ops llama-server llama-bench >>/w/build/app.log 2>&1' || { echo "BUILD FAILED"; grep -E 'error' ~/llm-work/build/app.log | head; exit 1; }
echo built
since=$(date +%s)
timeout 1500 $D -e GGML_VK_DISABLE_ASYNC=1 -e GGML_VK_MAX_IN_FLIGHT=2 localhost/llm-dev /w/build/app/bin/test-backend-ops test -b Vulkan0 -o FLASH_ATTN_EXT -p 'f16' >results/app-tests.txt 2>&1; code=$?
grep -E 'FAIL|tests passed' results/app-tests.txt | cut -c1-250 | tail -8
echo "test exit $code, cancelled: $(journalctl -k --no-pager --since @$since | grep -c 'Fence expiration')"
$D localhost/llm-dev /w/build/app/bin/test-backend-ops test -b Vulkan0 -o SOFT_MAX >results/app-softmax.txt 2>&1 || code=1; grep -E 'FAIL|tests passed' results/app-softmax.txt | cut -c1-200 | tail -4
[ $code = 0 ] || { echo "CHECKS FAILED, long prompts not started"; exit 1; }
for t in "$HOME/llm-work/long.txt" "$PWD/bench/text.txt"; do for m in qwen36-iq4 lfm25; do
  bench/serve.py bench/plans/19-packed-$m.json --rounds 1 --asks prose --text "$t"; done; done
dev/autosave.sh | head -1
