#!/bin/bash
# write-ops.sh [build]: time the output layer and the expert down+sum step with each switch of the experiment tree (src-write).
# "build" compiles first. Every setting runs twice, the second time in reverse order. Output: results/23-write-ops.txt
cd "$(dirname "$0")/.." || exit 1
systemctl --user is-active -q llm-final && { echo "the final tests are running"; exit 1; }
D="podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -v $HOME/llm-work:/w"; O=results/23-write-ops.txt; LOG=~/llm-work/build/write.log
if [ "$1" = build ]; then
  $D localhost/llm-dev bash -c 'cmake -S /w/src-write -B /w/build/write -G Ninja -DCMAKE_BUILD_TYPE=Release -DGGML_VULKAN=ON -DLLAMA_CURL=OFF >/w/build/write.log 2>&1 && cmake --build /w/build/write -j 8 --target test-backend-ops llama-server >>/w/build/write.log 2>&1' || { grep -E 'rror' $LOG | head -20; exit 1; }
  echo "$(date) built"; sleep 60; fi
ops(){ # settings
  local since; since=$(date +%s); echo "== $1"
  for c in 'MUL_MAT|type_a=q6_K,type_b=f32,m=248320' 'MOE_DOWN_SUM|n_mats=(256,n_used=8|64,n_used=4),m=2048'; do
    timeout 200 $D $(for e in $1; do echo "-e $e"; done) localhost/llm-dev /w/build/write/bin/test-backend-ops perf -b Vulkan0 -o "${c%%|*}" -p "${c#*|}" 2>&1 | grep 'us/run' | sed 's/ \+/ /g'; done
  echo "cancelled: $(journalctl -k --no-pager --since "@$since" | grep -c 'Fence expiration')"; }
S=("A=1" "GGML_VK_NO_MMVQ_Q6=1" "GGML_VK_NO_MMVQ_Q6=1 GGML_VK_RM_KQ=1" "GGML_VK_NO_MMVQ_Q6=1 GGML_VK_RM_KQ=4" "GGML_VK_RM_KQ_INT=2" "GGML_VK_RM_KQ_INT=4" "GGML_VK_DMMV_WG=2" "GGML_VK_RM_KQ_INT=2 GGML_VK_DMMV_WG=2"
   "GGML_VK_MOE_SUM_ROWS=1" "GGML_VK_MOE_SUM_ROWS=4" "GGML_VK_MOE_SUM_SG=16" "GGML_VK_MOE_SUM_SG=16 GGML_VK_MOE_SUM_ROWS=4" "GGML_VK_MOE_SUM_SG=8 GGML_VK_MOE_SUM_ROWS=4" "GGML_VK_DISABLE_FUSION=1")
{ echo "### $(date), limit $(cat /sys/class/powercap/intel-rapl-mmio:0/constraint_0_power_limit_uw)"; for s in "${S[@]}"; do ops "$s"; done; for ((i=${#S[@]}-1;i>=0;i--)); do ops "${S[$i]}"; done; } 2>&1 | tee -a $O
