#!/bin/bash
# stage13.sh LOG: after the job that writes LOG, times taller blocks, which hold all heads of one K/V head for 2 to 4 tokens
n=0; until grep -q '^\[exited with code' "$1"; do sleep 3; n=$((n+3)); [ $n -lt 2400 ] || exit 1; done
podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -v "$HOME/llm-work:/w" localhost/llm-dev \
  bash /w/small.sh default 8,4,32 8,4,64 8,4,128 8,2,64 8,4,64,1 16,4,32 16,8,32 16,16,32 16,8,64 16,16,64 16,8,32,1 32,8,32 32,16,32 32,16,16 32,16,32,1 default | tee ~/bin/raptorlake-llm/results/small-batch-tall.txt
