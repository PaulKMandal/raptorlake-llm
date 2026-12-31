#!/bin/bash
# attn.sh [-e VAR=VALUE]... NB KV-REGEX: times qwen36-iq4's attention step alone on the graphics chip (build "drain", test-backend-ops).
envs=(); while [ "$1" = -e ]; do envs+=(-e "$2"); shift 2; done
since=$(date +%s)
timeout 280 podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups "${envs[@]}" -v $HOME/llm-work:/w:ro localhost/llm-dev \
  /w/build/drain/bin/test-backend-ops perf -b Vulkan0 -o FLASH_ATTN_EXT -p "hsk=256,hsv=256,nh=2,.*kv=($2),nb=$1," 2>&1 |
  grep -oE 'kv=[0-9]+,nb=[0-9]+|[0-9.]+ us/run|[0-9.]+ [GT]FLOPS|rror.*' | paste - - - 
echo "cancelled: $(journalctl -k --no-pager --since @$since | grep -c 'Fence expiration')"
