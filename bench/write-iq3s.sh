#!/bin/bash
# write-iq3s.sh: first expert step of qwen36-iq4 (iq3_s, integer shader with a 512-entry table per workgroup), rows per group and group size. results/28-write-iq3s.txt
cd "$(dirname "$0")/.." || exit 1
systemctl --user is-active -q llm-final && { echo "the final tests are running"; exit 1; }
D="podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -v $HOME/llm-work:/w"; O=results/28-write-iq3s.txt
$D localhost/llm-dev bash -c 'cmake --build /w/build/write -j 8 --target test-backend-ops llama-server >/w/build/write.log 2>&1' || { grep error ~/llm-work/build/write.log | head; exit 1; }
echo "### $(date) built" | tee -a $O; sleep 20; i=0
for s in "GGML_VK_RM_IQ3S_ID=16" "GGML_VK_RM_IQ3S_ID=32" "GGML_VK_ID_WG=2" "GGML_VK_ID_WG=2 GGML_VK_RM_IQ3S_ID=16" "GGML_VK_ID_WG=2 GGML_VK_RM_IQ3S_ID=32" "A=1"; do i=$((i+1))
  r=$(BUILD=write BYTES=1500 PREDICT=32 TAG=-iq$i EXTRA="-e GGML_VK_MAX_IN_FLIGHT=2 $(for e in $s; do echo -n "-e $e "; done)" bench/profile.sh - qwen3.6-iq4/Qwen3.6-35B-A3B-UD-IQ4_XS.gguf 512 on --spec-type draft-mtp --spec-draft-n-max 2)
  { echo "== $s | $(echo "$r" | head -2 | paste -sd' ')"; bench/opsum.py results/profile-Qwen3.6-35B-A3B-UD-IQ4_XS-ub512-faon-iq$i.txt 2 | grep -E '^##|iq3_s|q3_K' ; } | tee -a $O
done
