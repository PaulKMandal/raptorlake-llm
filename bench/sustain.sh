#!/bin/bash
# sustain.sh SECONDS [KV]: repeats the attention step and logs its time beside graphics clock, throttle reasons and temperature.
C=/sys/class/drm/card1; secs=${1:-300}; kv=${2:-16384}; since=$(date +%s)
( while :; do echo "$(date +%s) S $(cat $C/gt_act_freq_mhz) $(cat $C/gt_cur_freq_mhz) $(for z in /sys/class/thermal/thermal_zone*; do [ "$(cat $z/type)" = x86_pkg_temp ] && cat $z/temp; done) $(grep -l 1 $C/gt/gt0/throttle_reason_* 2>/dev/null | sed 's/.*reason_//' | paste -sd,)"; sleep 1; done ) & s=$!
trap 'kill $s 2>/dev/null' EXIT
podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -v $HOME/llm-work:/w:ro localhost/llm-dev bash -c "
  end=\$((\$(date +%s)+$secs)); while [ \$(date +%s) -lt \$end ]; do
    r=\$(/w/build/drain/bin/test-backend-ops perf -b Vulkan0 -o FLASH_ATTN_EXT -p 'hsk=256,hsv=256,nh=2,.*kv=$kv,nb=2048,' 2>&1 | grep -oE '[0-9.]+ us/run'); echo \"\$(date +%s) T \$r\"; done"
kill $s; echo "cancelled: $(journalctl -k --no-pager --since @$since | grep -c 'Fence expiration')"
