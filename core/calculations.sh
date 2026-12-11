#!/usr/bin/env bash
# core/calculations.sh - Pure Bash integer/fixed-point math and unit formatters

calc_percent() {
    local part="${1:-0}" total="${2:-0}"
    if [[ -z "$total" || "$total" -le 0 || -z "$part" || "$part" -le 0 ]]; then
        echo 0
        return 0
    fi
    local pct=$(( (part * 100) / total ))
    [[ $pct -gt 100 ]] && pct=100
    echo "$pct"
}

calc_rate() {
    local delta="${1:-0}" elapsed="${2:-0}"
    if [[ -z "$elapsed" || "$elapsed" -le 0 || -z "$delta" || "$delta" -le 0 ]]; then
        echo 0
        return 0
    fi
    echo $(( delta / elapsed ))
}

clamp() {
    local val="${1:-0}" min="${2:-0}" max="${3:-100}"
    if [[ "$val" -lt "$min" ]]; then echo "$min"
    elif [[ "$val" -gt "$max" ]]; then echo "$max"
    else echo "$val"
    fi
}

format_bytes() {
    local bytes="${1:-0}"
    if [[ -z "$bytes" || "$bytes" -le 0 ]]; then
        echo "0 B"
        return 0
    fi
    if [[ "$bytes" -lt 1024 ]]; then
        echo "${bytes} B"
        return 0
    fi

    local spec
    for spec in "1099511627776:TB" "1073741824:GB" "1048576:MB" "1024:KB"; do
        local unit="${spec%%:*}" label="${spec##*:}"
        if [[ "$bytes" -ge "$unit" ]]; then
            printf "%d.%02d %s\n" "$(( bytes / unit ))" "$(( ((bytes % unit) * 100) / unit ))" "$label"
            return 0
        fi
    done
}

format_speed() {
    printf "%s/s\n" "$(format_bytes "${1:-0}")"
}

format_duration() {
    local total_sec="${1:-0}"
    if [[ -z "$total_sec" || "$total_sec" -le 0 ]]; then
        echo "0s"
        return 0
    fi

    local d=$(( total_sec / 86400 ))
    local h=$(( (total_sec % 86400) / 3600 ))
    local m=$(( (total_sec % 3600) / 60 ))
    local s=$(( total_sec % 60 ))

    if [[ $d -gt 0 ]]; then
        printf "%dd %02dh %02dm %02ds\n" "$d" "$h" "$m" "$s"
    elif [[ $h -gt 0 ]]; then
        printf "%dh %02dm %02ds\n" "$h" "$m" "$s"
    elif [[ $m -gt 0 ]]; then
        printf "%dm %02ds\n" "$m" "$s"
    else
        printf "%ds\n" "$s"
    fi
}
