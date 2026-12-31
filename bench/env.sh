#!/bin/bash
# Prints one JSON object with what affects a measurement: power source, limits, temperature, load.
r() { cat "$1" 2>/dev/null || echo null; }
printf '{"time":"%s","ac":%s,"battery":%s,"profile":"%s","epp":"%s","temp_c":%s,"load":%s,"avail_mb":%s}\n' \
  "$(date -Is)" "$(r /sys/class/power_supply/ACAD/online)" "$(r /sys/class/power_supply/BAT1/capacity)" \
  "$(r /etc/tuned/active_profile)" "$(r /sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference)" \
  "$(for z in /sys/class/thermal/thermal_zone*; do [ "$(cat $z/type)" = x86_pkg_temp ] && echo $(( $(cat $z/temp) / 1000 )); done | head -1 | grep . || echo null)" \
  "$(cut -d' ' -f1 /proc/loadavg)" "$(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo)"
