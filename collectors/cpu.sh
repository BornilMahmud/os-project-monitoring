#!/usr/bin/env bash
# collectors/cpu.sh - Read-only CPU hardware & utilization collector (/proc/stat, /proc/loadavg, /proc/cpuinfo)

CPU_INFO_MODEL="Unknown CPU"
CPU_INFO_CORES=1
CPU_INFO_PHYSICAL_CORES=1
CPU_INFO_LOGICAL_CORES=1
CPU_INFO_MHZ="N/A"
CPU_LOAD_1M="0.00"; CPU_LOAD_5M="0.00"; CPU_LOAD_15M="0.00"
CPU_LOAD_RUNNABLE=0; CPU_LOAD_TOTAL_PROCS=0
CPU_USAGE_TOTAL=0
declare -a CPU_USAGE_CORES=()
_PREV_TOTAL_ACTIVE=0; _PREV_TOTAL_TIME=0
declare -a _PREV_CORE_ACTIVE=() _PREV_CORE_TIME=()

cpu_collect_info() {
    local cpuinfo_file="${1:-/proc/cpuinfo}"
    if [[ ! -f "$cpuinfo_file" || ! -r "$cpuinfo_file" ]]; then
        CPU_INFO_MODEL="Unknown CPU"
        CPU_INFO_CORES=$(nproc 2>/dev/null || echo 1)
        CPU_INFO_PHYSICAL_CORES="$CPU_INFO_CORES"; CPU_INFO_LOGICAL_CORES="$CPU_INFO_CORES"
        return 0
    fi

    local model="" mhz="" cores=0 phys=0 line
    while IFS= read -r line || [[ -n "$line" ]]; do
        if [[ "$line" =~ ^model[[:space:]]+name[[:space:]]*:[[:space:]]*(.*)$ && -z "$model" ]]; then
            model="${BASH_REMATCH[1]}"
        elif [[ "$line" =~ ^processor[[:space:]]*:[[:space:]]*[0-9]+ ]]; then
            cores=$((cores + 1))
        elif [[ "$line" =~ ^cpu[[:space:]]+cores[[:space:]]*:[[:space:]]*([0-9]+) && $phys -eq 0 ]]; then
            phys="${BASH_REMATCH[1]}"
        elif [[ "$line" =~ ^cpu[[:space:]]+MHz[[:space:]]*:[[:space:]]*([0-9]+) && -z "$mhz" ]]; then
            mhz="${BASH_REMATCH[1]}"
        fi
    done < "$cpuinfo_file"

    CPU_INFO_MODEL="${model:-Unknown CPU}"
    [[ $cores -eq 0 ]] && cores=$(nproc 2>/dev/null || echo 1)
    CPU_INFO_CORES="$cores"; CPU_INFO_LOGICAL_CORES="$cores"
    CPU_INFO_PHYSICAL_CORES=$([[ $phys -gt 0 ]] && echo "$phys" || echo "$cores")

    if [[ -z "$mhz" && -r "/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq" ]]; then
        local raw_freq
        raw_freq=$(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq 2>/dev/null || echo 0)
        [[ $raw_freq -gt 0 ]] && mhz=$(( raw_freq / 1000 ))
    fi
    CPU_INFO_MHZ="${mhz:-N/A}"
}

cpu_collect_load() {
    local loadavg_file="${1:-/proc/loadavg}"
    if [[ ! -f "$loadavg_file" || ! -r "$loadavg_file" ]]; then
        CPU_LOAD_1M="0.00"; CPU_LOAD_5M="0.00"; CPU_LOAD_15M="0.00"
        CPU_LOAD_RUNNABLE=0; CPU_LOAD_TOTAL_PROCS=0
        return 0
    fi
    local l1 l5 l15 procs _
    read -r l1 l5 l15 procs _ < "$loadavg_file" || true
    CPU_LOAD_1M="${l1:-0.00}"; CPU_LOAD_5M="${l5:-0.00}"; CPU_LOAD_15M="${l15:-0.00}"
    if [[ "$procs" =~ ^([0-9]+)/([0-9]+)$ ]]; then
        CPU_LOAD_RUNNABLE="${BASH_REMATCH[1]}"; CPU_LOAD_TOTAL_PROCS="${BASH_REMATCH[2]}"
    fi
}

_cpu_calc_delta_pct() {
    local active="$1" total="$2" prev_act="$3" prev_tot="$4"
    if [[ $prev_tot -gt 0 && $total -gt $prev_tot ]]; then
        calc_percent "$(( active - prev_act ))" "$(( total - prev_tot ))"
    else
        echo 0
    fi
}

cpu_collect_stat() {
    local stat_file="${1:-/proc/stat}" line
    if [[ ! -f "$stat_file" || ! -r "$stat_file" ]]; then
        CPU_USAGE_TOTAL=0
        return 0
    fi

    while IFS= read -r line || [[ -n "$line" ]]; do
        if [[ "$line" =~ ^cpu([0-9]*)[[:space:]]+([0-9]+)[[:space:]]+([0-9]+)[[:space:]]+([0-9]+)[[:space:]]+([0-9]+)[[:space:]]+([0-9]+)[[:space:]]+([0-9]+)[[:space:]]+([0-9]+)[[:space:]]+([0-9]+) ]]; then
            local idx="${BASH_REMATCH[1]}"
            local active=$(( BASH_REMATCH[2] + BASH_REMATCH[3] + BASH_REMATCH[4] + BASH_REMATCH[7] + BASH_REMATCH[8] + BASH_REMATCH[9] ))
            local total=$(( active + BASH_REMATCH[5] + BASH_REMATCH[6] ))

            if [[ -z "$idx" ]]; then
                CPU_USAGE_TOTAL=$(_cpu_calc_delta_pct "$active" "$total" "$_PREV_TOTAL_ACTIVE" "$_PREV_TOTAL_TIME")
                _PREV_TOTAL_ACTIVE="$active"; _PREV_TOTAL_TIME="$total"
            else
                CPU_USAGE_CORES["$idx"]=$(_cpu_calc_delta_pct "$active" "$total" "${_PREV_CORE_ACTIVE[$idx]:-0}" "${_PREV_CORE_TIME[$idx]:-0}")
                _PREV_CORE_ACTIVE["$idx"]="$active"; _PREV_CORE_TIME["$idx"]="$total"
            fi
        fi
    done < "$stat_file"
}

cpu_collect() {
    cpu_collect_info
    cpu_collect_load
    cpu_collect_stat
}
