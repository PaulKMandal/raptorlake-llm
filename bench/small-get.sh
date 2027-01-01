#!/bin/bash
# small-get.sh: downloads the three smaller models of the before/after test (ABLATION.md) at fixed versions and checks them. Not during timed tests.
M=$HOME/.local/share/webui-local/models/small; mkdir -p "$M"; cd "$M" || exit 1
systemctl --user is-active -q llm-final && { echo "the final tests are running"; exit 1; }
ok=0; while read -r repo commit file sha; do
  if [ ! -f "$file" ]; then curl -fL -sS --retry 5 -C - -o "$file.part" "https://huggingface.co/$repo/resolve/$commit/$file" && echo "$sha  $file.part" | sha256sum -c --quiet && mv -n "$file.part" "$file" || { echo "FAILED: $file"; continue; }; fi
  ok=$((ok+1)); echo "$file ready"
done <<'L'
openbmb/MiniCPM5-15B-A2.5B-GGUF b88a7997e986940c7c55bb6f584ff73d2322ae66 MiniCPM5-15B-A2.5B-Q4_K_M.gguf 658e7b698a9ad0a7bd061b9a676a48c5c6acc0cf8bb98e327d6b3c8b306cf523
unsloth/Qwen3.5-9B-GGUF 3885219b6810b007914f3a7950a8d1b469d598a5 Qwen3.5-9B-UD-Q4_K_XL.gguf 6f5d30666c2d8ae16a306e616d95341dcf3cc46810df84d7e6f5a7d1e4c1b293
unsloth/gemma-4-E4B-it-GGUF bfc15c382204943c3a8fff0c750b94ae2364d7a3 gemma-4-E4B-it-UD-Q4_K_XL.gguf 3cf61de12daa015ee0f7b68e7b7c541405bf220e1e942bad8b47cab827d7df80
L
[ $ok = 3 ] && echo "all three ready"
