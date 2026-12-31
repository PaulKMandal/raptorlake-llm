#!/bin/bash
# compare.sh: are the images and builds here the same as on the first computer? Exit 1 if the app's files or a driver version differ.
cd "$(dirname "$0")" || exit 1; I=localhost/webui-local-models; bad=0
for x in "original app-original 25.0.7-2+deb13u1" "mesa26 app-original 26.1.6-1~bpo13+1" "final app-final 26.1.6-1~bpo13+1" "final-oldmesa app-final 25.0.7-2+deb13u1"; do set -- $x
  # libllama-server-impl.so contains hashes that change with every build; every other file must be identical
  if grep -v libllama-server-impl $2.sha256 | podman run --rm -i --entrypoint sha256sum $I:$1 -c --quiet -; then echo "same files   $1"; else echo "DIFFERENT FILES in $1"; bad=1; fi
  v=$(podman run --rm --entrypoint dpkg-query $I:$1 -W -f '${Version}' mesa-vulkan-drivers); [ "$v" = "$3" ] && echo "same driver  $1 $v" || { echo "DIFFERENT DRIVER in $1: $v, needed $3"; bad=1; }
done
v=$(podman run --rm --entrypoint rpm localhost/llm-dev -q mesa-vulkan-drivers gcc | xargs); [ "$v" = "mesa-vulkan-drivers-26.3.3-1.fc45.x86_64 gcc-16.2.1-3.fc45.x86_64" ] && echo "same driver  llm-dev" || { echo "DIFFERENT in llm-dev: $v"; bad=1; }
( cd "$HOME/llm-work" && sha256sum -c --quiet "$OLDPWD/native.sha256" 2>&1 ) | sed 's/^/native build: /' | tail -8
exit $bad
