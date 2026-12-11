#!/usr/bin/env bash
# collectors/battery.sh - Read-only battery & power telemetry (/sys/class/power_supply + WSL2 host)

BATTERY_PRESENT="false"; BATTERY_PERCENT="N/A"; BATTERY_STATUS="Not Present / AC"
BATTERY_HEALTH="N/A"; BATTERY_TECH="N/A"; BATTERY_POWER_W="0.0"; BATTERY_NAME="None"
BATTERY_RUNTIME="N/A"; BATTERY_VOLTAGE="N/A"
_BAT_LAST_HOST_CHECK=0

_battery_collect_wsl_host() {
    command -v powershell.exe >/dev/null 2>&1 || return 0
    local now; now=$(date +%s)
    # Cache host WMI query for 10s to keep 2s UI loop fast
    [[ $(( now - _BAT_LAST_HOST_CHECK )) -lt 10 ]] && return 0
    _BAT_LAST_HOST_CHECK="$now"

    local raw
    raw=$(powershell.exe -NoProfile -NonInteractive -Command "
        \$b = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1
        if (\$b) { \"\$(\$b.Name)|\$(\$b.EstimatedChargeRemaining)|\$(\$b.BatteryStatus)|\$(\$b.Status)|\$(\$b.Chemistry)|\$(\$b.EstimatedRunTime)|\$(\$b.DesignVoltage)\" }
    " 2>/dev/null | tr -d '\r' | head -n 1 || true)

    [[ -n "$raw" ]] || { BATTERY_PRESENT="false"; BATTERY_STATUS="Not Present / AC"; return 0; }

    IFS='|' read -r b_name b_pct b_code b_health b_chem b_run b_mv <<< "$raw"
    BATTERY_PRESENT="true"
    BATTERY_NAME="${b_name:-Host Battery}"
    [[ "$b_pct" =~ ^[0-9]+$ ]] && BATTERY_PERCENT="$b_pct" || BATTERY_PERCENT="N/A"
    BATTERY_HEALTH="${b_health:-OK}"

    case "$b_code" in
        1) BATTERY_STATUS="Discharging" ;;
        2) BATTERY_STATUS="AC Connected" ;;
        3) BATTERY_STATUS="Full" ;;
        6|7|8|9) BATTERY_STATUS="Charging" ;;
        *) BATTERY_STATUS="Active ($b_code)" ;;
    esac

    case "$b_chem" in
        6) BATTERY_TECH="Li-Ion" ;;
        8) BATTERY_TECH="Li-Poly" ;;
        2|*) BATTERY_TECH="Rechargeable" ;;
    esac

    if [[ "$b_run" =~ ^[0-9]+$ ]] && [[ $b_run -gt 0 && $b_run -lt 100000 ]]; then
        BATTERY_RUNTIME="${b_run} min"
    else
        BATTERY_RUNTIME="AC Mains"
    fi

    if [[ "$b_mv" =~ ^[0-9]+$ ]] && [[ $b_mv -gt 0 ]]; then
        BATTERY_VOLTAGE=$(printf "%d.%02d V" "$(( b_mv / 1000 ))" "$(( (b_mv % 1000) / 10 ))")
    fi
}

battery_collect() {
    local sys_root="${1:-/sys}"
    local ps_dir="$sys_root/class/power_supply"
    local -a bat_dirs=()

    if [[ -d "$ps_dir" ]]; then
        local bd d
        while IFS= read -r -d '' bd; do bat_dirs+=("$bd"); done < <(find "$ps_dir" -maxdepth 1 \( -name "BAT*" -o -name "battery*" \) -print0 2>/dev/null || true)
        if [[ ${#bat_dirs[@]} -eq 0 ]]; then
            while IFS= read -r -d '' d; do
                [[ -r "$d/type" && "$(cat "$d/type" 2>/dev/null)" == "Battery" ]] && bat_dirs+=("$d")
            done < <(find "$ps_dir" -mindepth 1 -maxdepth 1 -type d -print0 2>/dev/null || true)
        fi
    fi

    if [[ ${#bat_dirs[@]} -eq 0 ]]; then
        if [[ "$sys_root" == "/sys" && -f "/proc/version" ]] && grep -qi "microsoft" /proc/version 2>/dev/null; then
            _battery_collect_wsl_host
            return 0
        fi
        BATTERY_PRESENT="false"; BATTERY_PERCENT="N/A"; BATTERY_STATUS="Not Present / AC"
        BATTERY_HEALTH="N/A"; BATTERY_TECH="N/A"; BATTERY_POWER_W="0.0"; BATTERY_NAME="None"
        BATTERY_RUNTIME="N/A"; BATTERY_VOLTAGE="N/A"
        return 0
    fi

    local primary="${bat_dirs[0]}"
    BATTERY_NAME="$(basename "$primary")"; BATTERY_PRESENT="true"
    BATTERY_PERCENT="N/A"; BATTERY_STATUS="Unknown"; BATTERY_HEALTH="N/A"; BATTERY_TECH="N/A"; BATTERY_POWER_W="0.0"

    [[ -r "$primary/capacity" ]] && { local cap; cap=$(cat "$primary/capacity" 2>/dev/null || echo 0); [[ "$cap" =~ ^[0-9]+$ ]] && BATTERY_PERCENT="$cap"; }
    [[ -r "$primary/status" ]] && BATTERY_STATUS=$(cat "$primary/status" 2>/dev/null || echo "Unknown")
    [[ -r "$primary/health" ]] && BATTERY_HEALTH=$(cat "$primary/health" 2>/dev/null || echo "Good")
    [[ -r "$primary/technology" ]] && BATTERY_TECH=$(cat "$primary/technology" 2>/dev/null || echo "N/A")
    if [[ -r "$primary/power_now" ]]; then
        local p_now; p_now=$(cat "$primary/power_now" 2>/dev/null || echo 0)
        [[ "$p_now" =~ ^[0-9]+$ && $p_now -gt 0 ]] && BATTERY_POWER_W=$(printf "%d.%02d" "$(( p_now / 1000000 ))" "$(( (p_now % 1000000) / 10000 ))")
    fi
}
