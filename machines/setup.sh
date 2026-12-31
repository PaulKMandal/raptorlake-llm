#!/bin/bash
# setup.sh SUFFIX [BUNDLE-FOLDER]: prepares a second computer (Fedora 45 Workstation) for the final tests, as equal as possible to the first.
# Safe to run again: it continues where it stopped. It asks for the sudo password for the packages and for the power counters. It deletes nothing.
cd "$(dirname "$0")/.." || exit 1
S=${1:?suffix, for example i7-1370p}; B=${2:+$(realpath "$2")}; R=$PWD; M=$HOME/.local/share/webui-local/models; W=$HOME/llm-work
die(){ echo; echo "STOPPED: $*"; exit 1; }
[ "$(id -u)" != 0 ] || die "run this as your normal user, without sudo"
grep -q '^VERSION_ID=45' /etc/os-release || die "this is not Fedora 45"
[ -f "$M/.complete" ] || [ "$(df --output=avail -BG "$HOME" | tail -1 | tr -dc 0-9)" -ge 60 ] || die "less than 60 GB free"

echo "== 1. Same versions as the first computer"
gsettings set org.gnome.software download-updates false 2>/dev/null
mapfile -t want < machines/packages.txt; missing=()
for p in "${want[@]}"; do rpm -q "$p" >/dev/null || missing+=("$p"); done
[ ${#missing[@]} = 0 ] || sudo dnf install -y "${missing[@]}" || die "could not install: ${missing[*]}"
k=$(sed -n 's/^kernel-core-//p' machines/packages.txt)
if [ "$(uname -r)" != "$k" ]; then
  sudo grubby --set-default "/boot/vmlinuz-$k" || die "could not choose kernel $k"
  die "restart the computer now, then run this again (running $(uname -r), needed $k)"
fi

echo "== 2. Images and programs of the first computer"
if [ -n "$B" ]; then  # copied from the first computer with bundle.sh
  ( cd "$B" && sha256sum -c bundle.sha256 ) || die "the copied files are damaged"
  podman load -i "$B/images.tar" || die "could not load the images"
  mkdir -p "$W" && tar -C "$W" -xf "$B/builds.tar" || die "could not unpack the programs"
elif [ ! -x "$W/build/newest/bin/llama-server" ] || ! podman image exists localhost/webui-local-models:final-oldmesa; then
  machines/rebuild.sh || die "the rebuild failed or differs from the first computer"
fi
machines/compare.sh || die "the images are not the same as on the first computer"

echo "== 3. Models, 33 GB"
get(){ # folder file source sha256
  local f="$M/$1/$2"; mkdir -p "$M/$1"; [ ! -f "$f" ] || return 0
  curl -fL --retry 10 --retry-delay 5 -C - -o "$f.part" "https://huggingface.co/$3/$2" || die "download of $2 failed, run this again"
  echo "$4  $f.part" | sha256sum -c --quiet || { mv "$f.part" "$f.damaged"; die "$2 is not the same file; it was set aside as $f.damaged, run this again"; }
  mv "$f.part" "$f"
}
get qwen3.6-iq4 Qwen3.6-35B-A3B-UD-IQ4_XS.gguf unsloth/Qwen3.6-35B-A3B-MTP-GGUF/resolve/5bc3e238d916f48a861bac2f8a1990a0e9b7e98d df27a780435b7b45c2597536112ea3cb091f8544c3d0c3318d9f4258b31f7adf
get lfm2.5 LFM2.5-24B-A2B-UD-Q4_K_XL.gguf unsloth/LFM2.5-24B-A2B-GGUF/resolve/aacc77834f6aa568c93b4dbd6d295059736be98c a235d23638cc5549cb1ff61da7522c8a7e97f056f27093462a1e56f35aba91d8
touch "$M/.complete"

echo "== 4. Texts nobody tuned on"
check(){ ( cd "$W/heldout" 2>/dev/null && sha256sum -c --quiet "$R/machines/heldout.sha256" ); }
check 2>/dev/null || bench/heldout.py; check || die "the texts are not the same as on the first computer"

echo "== 5. Power counters, until the next restart"
sudo chown "$USER" /sys/class/powercap/intel-rapl:*/energy_uj; bench/power.py 2 | tee /dev/stderr | grep -q chip || die "no power data"
journalctl -k -n 1 >/dev/null 2>&1 || die "cannot read the kernel log, needed to notice cancelled work"

echo "== 6. Record and plans"
machines/record.sh > "machines/$S.txt"; machines/plans.py "$S" || die "could not write the plans"

echo "== 7. Short trial of our setup, not counted"
for m in qwen36-iq4 lfm25; do
  python3 -c 'import json,sys; p=json.load(open(sys.argv[1])); json.dump({"Full":p["Full"]},open(sys.argv[2],"w"))' "bench/plans/final-$m-$S.json" "bench/plans/trial-$m-$S.json"
  bench/serve.py "bench/plans/trial-$m-$S.json" --rounds 1 --asks prose --warmup --fixed --idle 5
  python3 - "results/trial-$m-$S.jsonl" <<'PY' || die "the trial of $m failed"
import json, sys
d = json.loads(open(sys.argv[1]).readlines()[-1])
sys.exit("failed" in d or d["cancelled"] > 0 or "chip" not in d["power"].get("whole_j", {}))
PY
done
echo; echo "READY. Keep the charger in and the lid open, then start all 540 runs with:"
echo "  systemd-run --user --unit llm-final --collect systemd-inhibit --what=sleep:idle $R/machines/run.sh $S"
