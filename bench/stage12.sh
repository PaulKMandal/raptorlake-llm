#!/bin/bash
# stage12.sh: builds src-drain and times the old attention shader with other block shapes for the small batches of writing
D="podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -v $HOME/llm-work:/w localhost/llm-dev"
$D bash -c 'cmake --build /w/build/drain -j 8 --target test-backend-ops >/w/build/drain-tests.log 2>&1' || { grep error "$HOME/llm-work/build/drain-tests.log" | head; exit 1; }
$D bash /w/small.sh default 1,1,64 1,1,32 1,1,128 1,1,256 4,1,32 4,1,64 4,1,128 4,4,32 4,4,64 4,4,128 8,1,32 8,1,64 8,8,32 8,8,64 8,8,128 1,1,64,1 4,1,64,1 4,4,64,1 8,8,64,1 4,4,64,0,64 8,8,64,0,64 8,8,64,0,256 default | tee ~/bin/raptorlake-llm/results/small-batch-tiles.txt
