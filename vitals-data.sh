#!/usr/bin/env bash

set -u

sample_seconds=0.25

human_bytes() {
  awk -v bytes="${1:-0}" 'BEGIN {
    split("B KiB MiB GiB TiB", units, " ")
    size = bytes + 0
    unit = 1
    while (size >= 1024 && unit < 5) { size /= 1024; unit++ }
    if (unit == 1) printf "%d %s", size, units[unit]
    else if (size >= 10) printf "%.0f %s", size, units[unit]
    else printf "%.1f %s", size, units[unit]
  }'
}

network_bytes() {
  awk -F'[: ]+' -v iface="$network_interface" '$2 == iface { print $3 + 0, $11 + 0; found=1 } END { if (!found) print "0 0" }' /proc/net/dev
}

disk_sectors() {
  awk -v device="$disk_device" '$3 == device { print $6 + 0, $10 + 0; found=1 } END { if (!found) print "0 0" }' /proc/diskstats
}

network_interface=$(ip route show default 2>/dev/null | awk 'NR == 1 { print $5 }')
if [[ -z $network_interface ]]; then
  network_interface=$(awk -F'[: ]+' 'NR > 2 && $2 != "lo" && $2 != "" { print $2; exit }' /proc/net/dev)
fi
network_interface=${network_interface:-unknown}
network_ip=$(ip -4 -o addr show dev "$network_interface" 2>/dev/null | awk 'NR == 1 { sub(/\/.*/, "", $4); print $4 }')
network_ip=${network_ip:-offline}

root_source=$(findmnt -n -o SOURCE / 2>/dev/null)
root_block_source=${root_source%%\[*}
disk_device=$(lsblk -n -o PKNAME "$root_block_source" 2>/dev/null | head -1)
disk_device=${disk_device:-$(basename "$root_block_source")}

read -r _ cpu_user_1 cpu_nice_1 cpu_system_1 cpu_idle_1 cpu_iowait_1 cpu_irq_1 cpu_softirq_1 cpu_steal_1 _ < /proc/stat
cpu_total_1=$((cpu_user_1 + cpu_nice_1 + cpu_system_1 + cpu_idle_1 + cpu_iowait_1 + cpu_irq_1 + cpu_softirq_1 + cpu_steal_1))
cpu_busy_1=$((cpu_total_1 - cpu_idle_1 - cpu_iowait_1))
read -r rx_1 tx_1 <<< "$(network_bytes)"
read -r disk_read_1 disk_write_1 <<< "$(disk_sectors)"

sleep "$sample_seconds"

read -r _ cpu_user_2 cpu_nice_2 cpu_system_2 cpu_idle_2 cpu_iowait_2 cpu_irq_2 cpu_softirq_2 cpu_steal_2 _ < /proc/stat
cpu_total_2=$((cpu_user_2 + cpu_nice_2 + cpu_system_2 + cpu_idle_2 + cpu_iowait_2 + cpu_irq_2 + cpu_softirq_2 + cpu_steal_2))
cpu_busy_2=$((cpu_total_2 - cpu_idle_2 - cpu_iowait_2))
read -r rx_2 tx_2 <<< "$(network_bytes)"
read -r disk_read_2 disk_write_2 <<< "$(disk_sectors)"

cpu_percent=$(awk -v busy1="$cpu_busy_1" -v busy2="$cpu_busy_2" -v total1="$cpu_total_1" -v total2="$cpu_total_2" 'BEGIN {
  delta = total2 - total1
  if (delta <= 0) print 0
  else printf "%d", 100 * (busy2 - busy1) / delta
}')

rx_rate=$(awk -v first="$rx_1" -v second="$rx_2" -v seconds="$sample_seconds" 'BEGIN { value=(second-first)/seconds; print (value > 0 ? value : 0) }')
tx_rate=$(awk -v first="$tx_1" -v second="$tx_2" -v seconds="$sample_seconds" 'BEGIN { value=(second-first)/seconds; print (value > 0 ? value : 0) }')
disk_read_rate=$(awk -v first="$disk_read_1" -v second="$disk_read_2" -v seconds="$sample_seconds" 'BEGIN { value=(second-first)*512/seconds; print (value > 0 ? value : 0) }')
disk_write_rate=$(awk -v first="$disk_write_1" -v second="$disk_write_2" -v seconds="$sample_seconds" 'BEGIN { value=(second-first)*512/seconds; print (value > 0 ? value : 0) }')

cpu_model=$(awk -F': ' '/model name/ { print $2; exit }' /proc/cpuinfo)
cpu_model=${cpu_model:-Unknown CPU}
cpu_frequency=$(awk -F': ' '/cpu MHz/ { total += $2; count++ } END { if (count) printf "%.1f GHz", total/count/1000; else print "--" }' /proc/cpuinfo)
cpu_temperature=$(for temperature_file in /sys/class/thermal/thermal_zone*/temp; do
  [[ -r $temperature_file ]] && head -1 "$temperature_file" && break
done | awk '{ printf "%.0f°C", $1/1000 }')
cpu_temperature=${cpu_temperature:---}

mem_total_kib=$(awk '/^MemTotal:/ { print $2 }' /proc/meminfo)
mem_available_kib=$(awk '/^MemAvailable:/ { print $2 }' /proc/meminfo)
mem_used_kib=$((mem_total_kib - mem_available_kib))
memory_percent=$(awk -v used="$mem_used_kib" -v total="$mem_total_kib" 'BEGIN { if (total) printf "%d", used*100/total; else print 0 }')
memory_used=$(human_bytes $((mem_used_kib * 1024)))
memory_total=$(human_bytes $((mem_total_kib * 1024)))
swap_total_kib=$(awk '/^SwapTotal:/ { print $2 }' /proc/meminfo)
swap_free_kib=$(awk '/^SwapFree:/ { print $2 }' /proc/meminfo)
swap_used=$(human_bytes $(((swap_total_kib - swap_free_kib) * 1024)))
swap_total=$(human_bytes $((swap_total_kib * 1024)))

read -r storage_total_bytes storage_used_bytes <<< "$(df -B1 --output=size,used / | awk 'NR == 2 { print $1, $2 }')"
storage_percent=$(awk -v used="$storage_used_bytes" -v total="$storage_total_bytes" 'BEGIN { if (total) printf "%d", used*100/total; else print 0 }')
storage_used=$(human_bytes "$storage_used_bytes")
storage_total=$(human_bytes "$storage_total_bytes")

gpu_name=$(lspci 2>/dev/null | awk -F': ' '/VGA compatible controller|3D controller/ { print $2; exit }')
gpu_name=${gpu_name:-Integrated graphics}
gpu_percent=$(for busy_file in /sys/class/drm/card*/device/gpu_busy_percent; do
  [[ -r $busy_file ]] && head -1 "$busy_file" && break
done)
gpu_percent=${gpu_percent:-0}

uptime_text=$(uptime -p 2>/dev/null | sed 's/^up //')
uptime_text=${uptime_text:-unknown}

jq -cn \
  --arg cpu_model "$cpu_model" \
  --arg cpu_percent "$cpu_percent" \
  --arg cpu_temperature "$cpu_temperature" \
  --arg cpu_frequency "$cpu_frequency" \
  --arg memory_percent "$memory_percent" \
  --arg memory_used "$memory_used" \
  --arg memory_total "$memory_total" \
  --arg swap_used "$swap_used" \
  --arg swap_total "$swap_total" \
  --arg network_down "$(human_bytes "$rx_rate")/s" \
  --arg network_up "$(human_bytes "$tx_rate")/s" \
  --arg network_interface "$network_interface" \
  --arg network_ip "$network_ip" \
  --arg disk_read "$(human_bytes "$disk_read_rate")/s" \
  --arg disk_write "$(human_bytes "$disk_write_rate")/s" \
  --arg disk_device "$disk_device" \
  --arg gpu_percent "$gpu_percent" \
  --arg gpu_name "$gpu_name" \
  --arg storage_percent "$storage_percent" \
  --arg storage_used "$storage_used" \
  --arg storage_total "$storage_total" \
  --arg root_source "$root_source" \
  --arg uptime "$uptime_text" \
  '{
    cpuModel: $cpu_model,
    cpuPercent: ($cpu_percent | tonumber),
    cpuTemperature: $cpu_temperature,
    cpuFrequency: $cpu_frequency,
    memoryPercent: ($memory_percent | tonumber),
    memoryUsed: $memory_used,
    memoryTotal: $memory_total,
    swapUsed: $swap_used,
    swapTotal: $swap_total,
    networkDown: $network_down,
    networkUp: $network_up,
    networkInterface: $network_interface,
    networkIp: $network_ip,
    diskRead: $disk_read,
    diskWrite: $disk_write,
    diskDevice: $disk_device,
    gpuPercent: ($gpu_percent | tonumber),
    gpuName: $gpu_name,
    storagePercent: ($storage_percent | tonumber),
    storageUsed: $storage_used,
    storageTotal: $storage_total,
    rootSource: $root_source,
    uptime: $uptime
  }'
