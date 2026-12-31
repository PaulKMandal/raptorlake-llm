#!/bin/bash
# bundle.sh FOLDER: on the first computer, packs the exact images and llama.cpp builds of the final tests. For the owner's own second computer.
set -e; D=${1:?folder}; mkdir -p "$D"; I=localhost/webui-local-models
podman save -m -o "$D/images.tar" $I:original $I:mesa26 $I:final $I:final-oldmesa localhost/llm-dev:latest
tar -C "$HOME/llm-work" -cf "$D/builds.tar" build/gcc-pin/bin build/newest/bin
podman images --no-trunc --format '{{.Repository}}:{{.Tag}} {{.ID}}' | grep -E "^$I:(original|mesa26|final|final-oldmesa) |^localhost/llm-dev:latest " | sort > "$D/images.txt"
( cd "$D" && sha256sum images.tar builds.tar images.txt > bundle.sha256 ); ls -lh "$D"
