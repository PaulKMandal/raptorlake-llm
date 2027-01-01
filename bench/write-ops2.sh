#!/bin/bash
# write-ops2.sh: output layer of qwen36-iq4 (q6_K) with more rows per group, forwards and backwards. Output: results/24-write-q6k.txt
cd "$(dirname "$0")/.." || exit 1
systemctl --user is-active -q llm-final && { echo "the final tests are running"; exit 1; }
S=("A=1" "GGML_VK_NO_MMVQ_Q6=1 GGML_VK_RM_KQ=4" "GGML_VK_NO_MMVQ_Q6=1 GGML_VK_RM_KQ=8" "GGML_VK_NO_MMVQ_Q6=1 GGML_VK_RM_KQ=16" "GGML_VK_RM_KQ_INT=4" "GGML_VK_RM_KQ_INT=8")
one(){ echo "$1: $(podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -v "$HOME/llm-work:/w" $(for e in $1; do echo "-e $e"; done) localhost/llm-dev \
  timeout 60 /w/build/write/bin/test-backend-ops perf -b Vulkan0 -o MUL_MAT -p 'type_a=q6_K,type_b=f32,m=248320' 2>&1 | grep -oE '[0-9.]+ us/run' | paste -sd' ')"; }
{ echo "### $(date) (1, 2, 3 tokens)"; for s in "${S[@]}"; do one "$s"; done; for ((i=${#S[@]}-1;i>=0;i--)); do one "${S[$i]}"; done; } | tee -a results/24-write-q6k.txt
