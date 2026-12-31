#!/bin/bash
# stage14.sh: how fast K x Q could be while writing, with every token and head sharing one pass over K
D="podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -v $HOME/llm-work:/w localhost/llm-dev"
$D bash -c 'cmake --build /w/build/drain -j 8 --target test-backend-ops >/w/build/drain-tests.log 2>&1' || { grep error "$HOME/llm-work/build/drain-tests.log" | head; exit 1; }
for r in 1 2; do timeout 60 $D /w/build/drain/bin/test-backend-ops perf -b Vulkan0 -o MUL_MAT -p 'm=24576,n=(1|3|8|24),k=256' 2>&1 | grep -oE 'n=[0-9]+,k=256|[0-9.]+ us/run' | paste - -; done | tee ~/bin/raptorlake-llm/results/decode-bound.txt
