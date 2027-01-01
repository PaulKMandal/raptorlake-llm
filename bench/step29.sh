#!/bin/bash
# step29.sh: build with the third fix as default, check it, try 4 rows, build llama-perplexity for old and new
cd "$(dirname "$0")/.." || exit 1
systemctl --user is-active -q llm-final && { echo "the final tests are running"; exit 1; }
D="podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -v $HOME/llm-work:/w"; O=results/28-write-iq3s.txt
$D localhost/llm-dev bash -c 'cmake --build /w/build/write -j 8 --target test-backend-ops llama-server llama-perplexity >/w/build/write.log 2>&1 && cmake --build /w/build/app -j 8 --target llama-perplexity >/w/build/app-ppl.log 2>&1' || { grep error ~/llm-work/build/{write,app-ppl}.log | head; exit 1; }
echo "### $(date) 32 lanes now the default" | tee -a $O
echo "check: $($D localhost/llm-dev /w/build/write/bin/test-backend-ops test -b Vulkan0 -o MUL_MAT_ID,MOE_DOWN_SUM,MOE_GATE_UP 2>&1 | grep -E 'tests passed|FAIL' | head -4 | cut -c1-160)" | tee -a $O
s="GGML_VK_RM_IQ3S_ID=4"; BUILD=write BYTES=1500 PREDICT=32 TAG=-iq7 EXTRA="-e GGML_VK_MAX_IN_FLIGHT=2 -e $s" bench/profile.sh - qwen3.6-iq4/Qwen3.6-35B-A3B-UD-IQ4_XS.gguf 512 on --spec-type draft-mtp --spec-draft-n-max 2
{ echo "== $s (32 lanes)"; bench/opsum.py results/profile-Qwen3.6-35B-A3B-UD-IQ4_XS-ub512-faon-iq7.txt 2 | sed -n '/batch=3/,$p;/^##/p' | head -24; } | tee -a $O
