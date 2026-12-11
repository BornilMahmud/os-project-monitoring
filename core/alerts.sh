#!/usr/bin/env bash
# core/alerts.sh - Strictly informational real-time threshold evaluator

ALERTS_ACTIVE_COUNT=0
MAX_ALERT_HISTORY=20
declare -a ALERT_TIME=() ALERT_METRIC=() ALERT_LEVEL=() ALERT_VALUE=() ALERT_THRESHOLD=() ALERT_MESSAGE=()
declare -a ALERT_ACTIVE_MSGS=()

alerts_init() {
    ALERTS_ACTIVE_COUNT=0
    ALERT_TIME=(); ALERT_METRIC=(); ALERT_LEVEL=(); ALERT_VALUE=(); ALERT_THRESHOLD=(); ALERT_MESSAGE=()
    ALERT_ACTIVE_MSGS=()
}

_add_alert() {
    local metric="$1" level="$2" val="$3" thresh="$4" msg="$5"
    ALERTS_ACTIVE_COUNT=$(( ALERTS_ACTIVE_COUNT + 1 ))
    ALERT_ACTIVE_MSGS+=("[${level}] ${metric}: ${val} (Limit: ${thresh}) - ${msg}")

    # Deduplicate consecutive identical log entries to avoid alert flooding
    local last_idx=$(( ${#ALERT_METRIC[@]} - 1 ))
    if [[ $last_idx -ge 0 && "${ALERT_METRIC[$last_idx]}" == "$metric" && "${ALERT_LEVEL[$last_idx]}" == "$level" && "${ALERT_VALUE[$last_idx]}" == "$val" ]]; then
        return 0
    fi

    ALERT_TIME+=("$(date +%H:%M:%S 2>/dev/null || echo "00:00:00")")
    ALERT_METRIC+=("$metric"); ALERT_LEVEL+=("$level")
    ALERT_VALUE+=("$val"); ALERT_THRESHOLD+=("$thresh"); ALERT_MESSAGE+=("$msg")

    if [[ ${#ALERT_TIME[@]} -gt $MAX_ALERT_HISTORY ]]; then
        ALERT_TIME=("${ALERT_TIME[@]:1}"); ALERT_METRIC=("${ALERT_METRIC[@]:1}")
        ALERT_LEVEL=("${ALERT_LEVEL[@]:1}"); ALERT_VALUE=("${ALERT_VALUE[@]:1}")
        ALERT_THRESHOLD=("${ALERT_THRESHOLD[@]:1}"); ALERT_MESSAGE=("${ALERT_MESSAGE[@]:1}")
    fi
}

_eval_threshold() {
    local val="$1" warn_t="$2" crit_t="$3" unit="$4" metric="$5" warn_msg="$6" crit_msg="$7"
    [[ "$val" =~ ^[0-9]+$ ]] || return 0
    if [[ $val -ge $crit_t ]]; then
        _add_alert "$metric" "CRITICAL" "${val}${unit}" "${warn_t}${unit}" "$crit_msg"
    elif [[ $val -ge $warn_t ]]; then
        _add_alert "$metric" "WARNING" "${val}${unit}" "${warn_t}${unit}" "$warn_msg"
    fi
}

alerts_evaluate() {
    local cpu="${1:-0}" mem="${2:-0}" temp="${3:-N/A}" disk="${4:-0}"
    [[ "${CFG_ENABLE_ALERTS:-true}" == "true" ]] || return 0

    ALERTS_ACTIVE_COUNT=0
    ALERT_ACTIVE_MSGS=()
    _eval_threshold "$cpu" "${CFG_CPU_ALERT_THRESHOLD:-85}" 95 "%" "CPU" "High CPU utilization" "Severe CPU saturation"
    _eval_threshold "$mem" "${CFG_MEM_ALERT_THRESHOLD:-90}" 98 "%" "MEM" "High memory consumption" "Critical low memory"
    _eval_threshold "$temp" "${CFG_TEMP_ALERT_THRESHOLD:-80}" 95 "°C" "TEMP" "High thermal sensor reading" "Critical thermal limit reached"
    _eval_threshold "$disk" "${CFG_DISK_ALERT_THRESHOLD:-90}" 95 "%" "DISK" "High storage utilization" "Filesystem almost full"
}
