#!/bin/bash
# write-moe.sh: expert down+sum step of lfm25 in the real model, by setting (short text, 48 tokens written). Output: results/25-write-moe.txt
cd "$(dirname "$0")/.." || exit 1
systemctl --user is-active -q llm-final && { echo "the final tests are running"; exit 1; }
i=0; echo "### $(date)" >> results/25-write-moe.txt
for s in "A=1" "GGML_VK_MOE_SUM_ROWS=1" "GGML_VK_MOE_SUM_ROWS=4" "GGML_VK_MOE_SUM_SG=16" "GGML_VK_MOE_SUM_SG=16 GGML_VK_MOE_SUM_ROWS=4" "GGML_VK_MOE_SUM_SG=8 GGML_VK_MOE_SUM_ROWS=4" "A=1"; do i=$((i+1))
  r=$(BUILD=write BYTES=3000 PREDICT=48 TAG=-moe$i EXTRA="-e GGML_VK_MAX_IN_FLIGHT=2 $(for e in $s; do echo -n "-e $e "; done)" bench/profile.sh - lfm2.5/LFM2.5-24B-A2B-UD-Q4_K_XL.gguf 512 on)
  { echo "== $s | $(echo "$r" | head -2 | paste -sd' ')"; bench/opsum.py results/profile-LFM2.5-24B-A2B-UD-Q4_K_XL-ub512-faon-moe$i.txt 1 | head -9; } | tee -a results/25-write-moe.txt
done
