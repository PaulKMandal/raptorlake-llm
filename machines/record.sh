#!/bin/bash
# record.sh: prints this computer's hardware, versions, drivers and power settings. No serial numbers or disk ids.
r(){ echo "## $1"; shift; "$@" 2>&1; echo; }
echo "# Recorded $(date -Is)"
r system grep -E '^(PRETTY_NAME|VARIANT|VERSION_ID)' /etc/os-release
r kernel uname -srvm
r "kernel options" sed -E 's/(UUID=|root=|resume=|rd\.luks\.uuid=)[^ ]*/\1(removed)/g' /proc/cmdline
r processor sh -c 'lscpu | grep -E "Model name|^CPU\(s\)|Thread|Core|MHz|L[123]|Stepping"; grep -m1 microcode /proc/cpuinfo'
r memory sh -c 'free -m; cat /proc/swaps'
r "machine and firmware" sh -c 'cd /sys/class/dmi/id; for i in sys_vendor product_name bios_version bios_date; do echo "$i: $(cat $i)"; done'
r graphics bash -c 'lspci -nnk | grep -A3 -Ei "vga|display"; for i in /sys/class/drm/card*/gt_{min,max,boost,RP0,RPn}_freq_mhz; do [ -r $i ] && echo "$i: $(cat $i)"; done'
r "graphics time limits" bash -c 'cat /sys/class/drm/card*/engine/*/{preempt_timeout_ms,heartbeat_interval_ms,timeslice_duration_ms} | sort | uniq -c'
r "graphics firmware" sh -c 'journalctl -k -b --no-pager -o cat | grep -Ei "i915.*(guc|huc|dmc)" | head -8'
r power bash -c 'tuned-adm active; cat /sys/devices/system/cpu/cpu0/cpufreq/{scaling_driver,scaling_governor,energy_performance_preference}; for z in /sys/class/powercap/intel-rapl*:0; do for c in 0 1 2; do [ -r $z/constraint_${c}_power_limit_uw ] && echo "$z $(cat $z/constraint_${c}_name) $(cat $z/constraint_${c}_power_limit_uw)"; done; done'
r packages rpm -q kernel-core linux-firmware intel-gpu-firmware microcode_ctl mesa-vulkan-drivers podman crun conmon container-selinux gnome-shell thermald tuned tuned-ppd python3 glibc
r security sh -c 'getenforce; mokutil --sb-state'
r desktop sh -c 'echo "$XDG_CURRENT_DESKTOP $XDG_SESSION_TYPE"'
r disk df -h "$HOME"
