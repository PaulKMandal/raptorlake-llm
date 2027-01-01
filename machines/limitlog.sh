#!/bin/bash
# limitlog.sh SECONDS FILE: every SECONDS, append the power limits, lap mode, platform profile and charger state to a CSV. Reads only.
S=${1:?seconds}; F=${2:?file}; Z=/sys/class/powercap; U=/sys/class/power_supply/ucsi-source-psy-USBC000:002
r(){ cat "$1" 2>/dev/null || echo; }
[ -s "$F" ] || echo "time,mmio_pl1_uw,mmio_pl2_uw,msr_pl1_uw,msr_pl2_uw,lapmode,profile,ac_online,bat_status,bat_power_uw,bat_capacity,pd_voltage_uv,pd_current_ua" > "$F"
while :; do
  echo "$(date -Is),$(r $Z/intel-rapl-mmio:0/constraint_0_power_limit_uw),$(r $Z/intel-rapl-mmio:0/constraint_1_power_limit_uw),$(r $Z/intel-rapl:0/constraint_0_power_limit_uw),$(r $Z/intel-rapl:0/constraint_1_power_limit_uw),$(r /sys/devices/platform/thinkpad_acpi/dytc_lapmode),$(r /sys/firmware/acpi/platform_profile),$(r /sys/class/power_supply/AC/online),$(r /sys/class/power_supply/BAT0/status),$(r /sys/class/power_supply/BAT0/power_now),$(r /sys/class/power_supply/BAT0/capacity),$(r $U/voltage_now),$(r $U/current_now)" >> "$F"
  sleep "$S"
done
