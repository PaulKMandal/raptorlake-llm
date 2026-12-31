#!/bin/bash
# rebuild.sh: builds the images and llama.cpp builds of the final tests from public sources, and compares them with the fingerprints
# of the first computer. The app's files must be identical. The two builds with -march=native may differ, because GCC writes the
# processor's cache sizes into its options; that is reported and belongs in the record.
set -e; cd "$(dirname "$0")"; here=$PWD; W=$HOME/llm-work; I=localhost/webui-local-models; mkdir -p "$W/build"
[ -d "$W/webui-local/.git" ] || git clone -q https://github.com/PaulKMandal/WebUI-Local "$W/webui-local"
at(){ git -C "$W/webui-local" checkout -q --detach "$1"; }
src(){ [ -d "$W/$1/.git" ] || { git init -q "$W/$1"; git -C "$W/$1" fetch -q --depth 1 https://github.com/ggml-org/llama.cpp "$2"; git -C "$W/$1" checkout -q FETCH_HEAD; }; [ "$(git -C "$W/$1" rev-parse HEAD)" = "$2" ]; }
echo "-- app as shipped (main, dbb17a4)"; at dbb17a4; podman build -q -t $I:original -f "$W/webui-local/server/Containerfile" "$W/webui-local"
echo "-- finished setup (raptorlake-tuning, 9755186)"; at 9755186; podman build -q -t $I:final -f "$W/webui-local/server/Containerfile" "$W/webui-local"
echo "-- as shipped with new Mesa, finished setup with old Mesa"
podman build -q -t $I:mesa26 - <<'C'
FROM localhost/webui-local-models:original
RUN echo "deb http://deb.debian.org/debian trixie-backports main" > /etc/apt/sources.list.d/backports.list && apt-get update -qq && apt-get install -qqy --no-install-recommends -t trixie-backports mesa-vulkan-drivers && rm -rf /var/lib/apt/lists/*
C
podman build -q -t $I:final-oldmesa - <<'C'
FROM localhost/webui-local-models:final AS new
FROM localhost/webui-local-models:original
COPY --from=new /opt/llama /opt/llama
C
echo "-- plain llama.cpp, the app's version and b13866"
podman image exists localhost/llm-dev || podman build -q -t localhost/llm-dev -f ../dev/Containerfile ../dev
src src-pin 5f73971935fcf0c8a5fbd422d6423b9213c26948; src src-newest 7d9b57b782f3a37bbbae382aa725c459ff0b5705
for b in "gcc-pin src-pin" "newest src-newest"; do set -- $b
  podman run --rm --security-opt label=disable -v "$W:/w" localhost/llm-dev sh -ec "cmake -S /w/$2 -B /w/build/$1 -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_C_COMPILER=gcc -DCMAKE_CXX_COMPILER=g++ \
    -DGGML_NATIVE=ON -DGGML_VULKAN=ON -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF -DLLAMA_BUILD_MTMD=OFF -DLLAMA_BUILD_UI=OFF >/w/build/$1.log 2>&1; cmake --build /w/build/$1 -j 8 --target llama-server >>/w/build/$1.log 2>&1" || { echo "STOPPED: build of $1 failed, see $W/build/$1.log"; exit 1; }
done
"$here/compare.sh"
