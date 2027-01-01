#!/bin/bash
# newest-image.sh: localhost/webui-local-models:newest-mesa26 = :mesa26 with /opt/llama built from plain llama.cpp 7d9b57b (the old "E" version),
# by the same steps as the app's server/Containerfile (Debian 13 builder, GCC 14, same cmake flags, no patches). Against plain llama.cpp in
# :mesa26 (5f73971), only the llama.cpp version differs. Then checks: same Mesa and libraries as :mesa26, and the compiler in --version.
cd "$(dirname "$0")/.." || exit 1
systemctl --user is-active -q llm-final && { echo "tests are running"; exit 1; }
I=localhost/webui-local-models; L=~/llm-work/build/image-newest-mesa26.log
podman build -q -t $I:newest-mesa26 -f - ~/llm-work >$L 2>&1 <<'C' || { echo "BUILD FAILED"; tail -15 $L | cut -c1-300; exit 1; }
FROM docker.io/library/debian:trixie-slim AS llama
RUN apt-get update -qq && apt-get install -qqy --no-install-recommends \
      git ca-certificates g++ cmake ninja-build glslc libvulkan-dev spirv-headers libssl-dev
ARG LLAMA=7d9b57b782f3a37bbbae382aa725c459ff0b5705
ARG JOBS=8
RUN git init -q /src && cd /src && git fetch -q --depth 1 https://github.com/ggml-org/llama.cpp $LLAMA && git checkout -q FETCH_HEAD
RUN cmake -S /src -B /build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/opt/llama \
      -DGGML_VULKAN=ON -DGGML_NATIVE=OFF -DGGML_BACKEND_DL=ON -DGGML_CPU_ALL_VARIANTS=ON \
      -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF \
 && cmake --build /build -j $JOBS --target llama-server $(cmake --build /build --target help | grep -oE '^ggml-(cpu|vulkan)[a-z0-9_-]*: phony' | cut -d: -f1 | sort -u) \
 && mkdir -p /opt/llama && cp -a /build/bin/. /opt/llama/
FROM localhost/webui-local-models:mesa26
RUN rm -rf /opt/llama
COPY --from=llama /opt/llama /opt/llama
C
for t in mesa26 newest-mesa26; do
  echo "== $t"; podman run --rm --entrypoint sh $I:$t -c "dpkg-query -W -f '\${Package} \${Version}\n' mesa-vulkan-drivers libc6 libstdc++6 libvulkan1 libgomp1; /opt/llama/llama-server --version 2>&1 | grep -iE 'version|built'"
done
