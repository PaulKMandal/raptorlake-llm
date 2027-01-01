#!/bin/bash
# write-gateup.sh: first expert step (gate+up) of qwen36-iq4 in the real model, by setting (short text, 48 tokens written). Output: results/27-write-gateup.txt
cd "$(dirname "$0")/.." || exit 1
systemctl --user is-active -q llm-final && { echo "the final tests are running"; exit 1; }
D="podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -v $HOME/llm-work:/w"
$D localhost/llm-dev bash -c 'cmake --build /w/build/write -j 8 --target test-backend-ops llama-server >/w/build/write.log 2>&1' || { grep error ~/llm-work/build/write.log | head; exit 1; }
O=results/27-write-gateup.txt; echo "### $(date) built" | tee -a $O
F="GGML_VK_MOE_GU_ANY=1 GGML_VK_MOE_GU_TOK=8"
for s in "$F" "$F GGML_VK_MOE_GU_SG=16" "GGML_VK_NO_MMVQ_TYPES=iq3_s,q3_K,iq4_xs"; do
  echo "check $s: $($D $(for e in $s; do echo "-e $e"; done) localhost/llm-dev /w/build/write/bin/test-backend-ops test -b Vulkan0 -o MOE_GATE_UP,MUL_MAT_ID,MOE_DOWN_SUM 2>&1 | grep -E 'tests passed|FAIL' | head -4 | cut -c1-160)" | tee -a $O; done
sleep 30; i=0
for s in "A=1" "$F" "$F GGML_VK_MOE_GU_SG=16" "GGML_VK_NO_MMVQ_TYPES=iq3_s,q3_K,iq4_xs" "GGML_VK_MOE_SUM_SG=32" "A=1"; do i=$((i+1))
  r=$(BUILD=write BYTES=3000 PREDICT=48 TAG=-gu$i EXTRA="-e GGML_VK_MAX_IN_FLIGHT=2 $(for e in $s; do echo -n "-e $e "; done)" bench/profile.sh - qwen3.6-iq4/Qwen3.6-35B-A3B-UD-IQ4_XS.gguf 512 on --spec-type draft-mtp --spec-draft-n-max 2)
  { echo "== $s | $(echo "$r" | head -2 | paste -sd' ')"; bench/opsum.py results/profile-Qwen3.6-35B-A3B-UD-IQ4_XS-ub512-faon-gu$i.txt 2 | grep -E '^##|batch=3|GATE_UP|m=248320' | head -12; } | tee -a $O
done
