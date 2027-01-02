#!/bin/bash
# prep-i7.sh: the heavy preparation for the runs after the six rounds (hourly-check.md step 7a). Called by machines/after-rounds-i7.sh
# between its stages 2 and 3, inside llm-final, when nothing is being timed. Each part leaves a marker in ~/llm-work/prep/ and is not done twice.
# Output in results/i7-1370p-prep.txt. Exit 1 only if something that later stages need is broken; a failed part is written down and skipped.
#  a. smaller models: the repos, commits and sha256 of bench/small-get.sh (read from that file, so they cannot drift)
#  b. quality test (the first laptop's experiment 4, bench/quality-heldout.sh): llama-perplexity of the app's old llama.cpp (build/app:
#     5f73971 + llama-intel-attention.patch, as in image :final) and the new one (build/write: + llama-intel-writing.patch, as in :final2),
#     both from ~/llm-work/webui-local 8026168, built in llm-dev with the same flags. results/32-quality-heldout-i7-1370p.txt
#  c. official model files: LiquidAI's Q4_K_M as published; Qwen's official BF16 safetensors converted with the pinned llama.cpp's
#     convert_hf_to_gguf.py (MTP layers kept, the default) and quantised to Q4_K_M with the pinned llama-quantize, no imatrix.
#     Then machines/official-plans-i7.py.
cd "$(dirname "$0")/.." || exit 1
W=$HOME/llm-work; M=$HOME/.local/share/webui-local/models; P=$W/prep; mkdir -p "$P"; R=$PWD
exec >>results/i7-1370p-prep.txt 2>&1
say(){ echo "$(date '+%F %T') $*"; }
done_(){ [ -e "$P/$1" ]; }
mark(){ touch "$P/$1"; say "$1 done"; }
PULL="curl -fL -sS --retry 10 --retry-delay 20 -C -"
get(){ # repo commit file sha256 destdir
  local d=$5; mkdir -p "$d"; [ -f "$d/$3" ] && return 0
  $PULL -o "$d/$3.part" "https://huggingface.co/$1/resolve/$2/$3" && echo "$4  $d/$3.part" | sha256sum -c --quiet && mv -n "$d/$3.part" "$d/$3"; }
DEV="podman run --rm --security-opt label=disable -v $W:/w localhost/llm-dev"
say "### prep-i7.sh start, limit $(cat /sys/class/powercap/intel-rapl-mmio:0/constraint_0_power_limit_uw)"

# a. smaller models
if ! done_ small; then ok=0
  while read -r repo commit file sha; do get "$repo" "$commit" "$file" "$sha" "$M/small" && { ok=$((ok+1)); say "small: $file ready"; } || say "small: FAILED $file"
  done < <(sed -n "/^done <<'L'/,/^L$/p" bench/small-get.sh | sed '1d;$d')
  [ $ok = 3 ] && mark small; fi

# b. quality test
if ! done_ write-build; then
  if [ ! -d "$W/src-write/.git" ]; then cp -a "$W/src-pin" "$W/src-write" &&
    git -C "$W/src-write" apply "$W/webui-local/patches/llama-intel-attention.patch" "$W/webui-local/patches/llama-intel-writing.patch" || { say "write: PATCH FAILED"; rm -rf "$W/src-write"; }; fi
  [ -d "$W/src-write/.git" ] && $DEV sh -ec 'cmake -S /w/src-write -B /w/build/write -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_C_COMPILER=gcc -DCMAKE_CXX_COMPILER=g++ -DGGML_NATIVE=ON -DGGML_VULKAN=ON -DLLAMA_BUILD_TESTS=ON -DLLAMA_BUILD_EXAMPLES=OFF >/w/build/write.log 2>&1
    cmake --build /w/build/write -j 8 --target llama-perplexity >>/w/build/write.log 2>&1
    cmake --build /w/build/app -j 8 --target llama-perplexity >/w/build/app-perplexity.log 2>&1' && mark write-build || say "write: BUILD FAILED, see ~/llm-work/build/write.log and app-perplexity.log"
  { git -C "$W/src-write" rev-parse HEAD; git -C "$W/src-write" diff | sha256sum; git -C "$W/src-app" diff | sha256sum; } | sed 's/^/write source: /'
fi
if done_ write-build && ! done_ quality; then
  O=results/32-quality-heldout-i7-1370p.txt; since=$(date +%s); echo "### $(date), limit $(cat /sys/class/powercap/intel-rapl-mmio:0/constraint_0_power_limit_uw), as bench/quality-heldout.sh" >>$O
  D="podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -v $W:/w:ro -v $M:/models:ro -e GGML_VK_DISABLE_ASYNC=1 -e GGML_VK_MAX_IN_FLIGHT=2 localhost/llm-dev"
  for c in "qwen3.6-iq4/Qwen3.6-35B-A3B-UD-IQ4_XS.gguf 1" "qwen3.6-iq4/Qwen3.6-35B-A3B-UD-IQ4_XS.gguf 3" "lfm2.5/LFM2.5-24B-A2B-UD-Q4_K_XL.gguf 1" "lfm2.5/LFM2.5-24B-A2B-UD-Q4_K_XL.gguf 3"; do set -- $c; for b in app write; do
    s=$(date +%s); r=$($D timeout 2400 /w/build/$b/bin/llama-perplexity -m /models/$1 -ngl 99 --fit on -fa on -f /w/heldout/prose-long.txt -c 512 -b 512 -ub $2 --chunks 15 2>&1)
    echo "$(basename $1 .gguf), $2 at a time, $b: $(echo "$r" | grep -E '^\[1\]|Final estimate' | paste -sd' ') ($(($(date +%s)-s)) s)$(echo "$r" | grep -iE 'error|nan' | head -2)" >>$O; done; done
  echo "cancelled: $(journalctl -k --no-pager --since @$since | grep -c 'Fence expiration')" >>$O; cat $O | tail -10; mark quality
fi

# c. official model files
if ! done_ official-lfm; then
  get LiquidAI/LFM2.5-24B-A2B-GGUF d790f111166905bfb36a81e12a403701ac23a1ca LFM2.5-24B-A2B-Q4_K_M.gguf d3334405b96228eb9908cdebb5c6194908f2da64282bda852afc3a3910c64e7d "$M/official" && mark official-lfm || say "official lfm: FAILED"; fi
Q=Qwen/Qwen3.6-35B-A3B; QC=345d467b117d1fd5eda9b879a5988de9ae5f47a7; B=$W/qwen-bf16
if ! done_ official-qwen; then
  if ! done_ qwen-download; then
    curl -fsS "https://huggingface.co/api/models/$Q/tree/$QC" -o "$P/qwen-tree.json" && python3 -c '
import json,sys
for f in json.load(open(sys.argv[1])):
  if f["type"]=="file": print(f["path"], (f.get("lfs") or {}).get("oid","-"))' "$P/qwen-tree.json" >"$P/qwen-files.txt"
    bad=0; while read -r f sha; do mkdir -p "$B"; [ -f "$B/$f" ] && continue
      $PULL -o "$B/$f.part" "https://huggingface.co/$Q/resolve/$QC/$f" || { bad=1; continue; }
      [ "$sha" = - ] || echo "$sha  $B/$f.part" | sha256sum -c --quiet || { say "qwen: CHECKSUM FAILED $f"; rm -f "$B/$f.part"; bad=1; continue; }
      mv "$B/$f.part" "$B/$f"; done <"$P/qwen-files.txt"
    [ $bad = 0 ] && [ -s "$P/qwen-files.txt" ] && mark qwen-download || say "qwen download: incomplete, will continue next time"; fi
  if done_ qwen-download && ! done_ qwen-gguf; then
    # the pinned llama.cpp's converter and its own gguf-py, in a plain Python container, requirements as the converter names them
    podman run --rm --security-opt label=disable -v "$W/src-pin:/src:ro" -v "$B:/in:ro" -v "$W:/w" docker.io/library/python:3.12-slim-trixie sh -ec '
      python3 -m venv /tmp/v; /tmp/v/bin/pip install -q -r /src/requirements/requirements-convert_hf_to_gguf.txt
      PYTHONPATH=/src/gguf-py /tmp/v/bin/python /src/convert_hf_to_gguf.py /in --outtype bf16 --outfile /w/qwen-bf16.gguf.part' >$W/build/qwen-convert.log 2>&1 &&
      mv "$W/qwen-bf16.gguf.part" "$W/qwen-bf16.gguf" && mark qwen-gguf || { say "qwen convert: FAILED, see ~/llm-work/build/qwen-convert.log"; tail -5 $W/build/qwen-convert.log; }; fi
  if done_ qwen-gguf && ! done_ official-qwen; then
    $DEV sh -ec 'cmake -S /w/src-pin -B /w/build/quant -G Ninja -DCMAKE_BUILD_TYPE=Release -DGGML_VULKAN=OFF -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF >/w/build/quant.log 2>&1
      cmake --build /w/build/quant -j 8 --target llama-quantize >>/w/build/quant.log 2>&1
      mkdir -p /w/official-out; /w/build/quant/bin/llama-quantize /w/qwen-bf16.gguf /w/official-out/Qwen3.6-35B-A3B-Q4_K_M.gguf Q4_K_M >/w/build/qwen-quantize.log 2>&1' &&
      mkdir -p "$M/official" && mv "$W/official-out/Qwen3.6-35B-A3B-Q4_K_M.gguf" "$M/official/" && mark official-qwen || { say "qwen quantize: FAILED, see ~/llm-work/build/qwen-quantize.log"; tail -5 $W/build/qwen-quantize.log; }
    grep -ciE "mtp|nextn" $W/build/qwen-convert.log | sed 's/^/qwen convert log lines naming MTP or NextN: /'; fi
fi
if done_ official-qwen && done_ official-lfm; then
  (cd "$M/official" && sha256sum *.gguf) | sed 's/^/official: /'
  rm -rf "$B" "$W/qwen-bf16.gguf"
  [ -e "$P/official-plans" ] || { python3 machines/official-plans-i7.py && mark official-plans; }
fi
say "prep-i7.sh end: $(ls $P | tr '\n' ' ')"
