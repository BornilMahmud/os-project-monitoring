#!/usr/bin/env bash
# collectors/thermals.sh - Read-only thermal zones, hwmon sensors/fans, and WSL2 motherboard probes

THERMAL_STATUS="UNAVAILABLE"; THERMAL_COUNT=0; THERMAL_CPU_TEMP="N/A"
THERMAL_AVG_TEMP="N/A"; THERMAL_MAX_TEMP="N/A"; THERMAL_FAN_COUNT=0
declare -a THERMAL_NAMES=() THERMAL_TEMPS=() THERMAL_FAN_NAMES=() THERMAL_FAN_RPM=()
declare -a THERMAL_PROBE_NAMES=() THERMAL_PROBE_STATUS=() THERMAL_PROBE_VALS=()
THERMAL_HOST_PROBES=""; THERMAL_HOST_FANS=""
_THERMAL_WSL_LAST=0; _THERMAL_HAS_OHM=0

_thermal_read_label() {
    local input_path="$1" fallback="$2" label_file="${1%_input}_label"
    if [[ -r "$label_file" ]]; then
        local custom; custom=$(head -n 1 "$label_file" 2>/dev/null || true)
        [[ -n "$custom" ]] && { echo "${fallback} - ${custom}"; return 0; }
    fi
    echo "$fallback"
}

_thermal_finalize_stats() {
    THERMAL_COUNT="${#THERMAL_NAMES[@]}"; THERMAL_FAN_COUNT="${#THERMAL_FAN_NAMES[@]}"
    if [[ $THERMAL_COUNT -gt 0 ]]; then
        THERMAL_STATUS="OK"
        local sum=0 max_t=0 t
        for t in "${THERMAL_TEMPS[@]}"; do
            sum=$(( sum + t ))
            [[ $t -gt $max_t ]] && max_t="$t"
        done
        THERMAL_AVG_TEMP=$(( sum / THERMAL_COUNT ))
        THERMAL_MAX_TEMP="$max_t"
        if [[ "$THERMAL_CPU_TEMP" == "N/A" ]]; then
            THERMAL_CPU_TEMP="${THERMAL_TEMPS[0]}"
        fi
    fi
    return 0
}

_thermal_collect_wsl_host() {
    command -v powershell.exe >/dev/null 2>&1 || return 0
    local now; now=$(date +%s)
    # Refresh static SMBIOS probes once; refresh every 4s only if live OHM/LHM provider exists
    if [[ $_THERMAL_WSL_LAST -gt 0 ]]; then
        [[ $_THERMAL_HAS_OHM -eq 0 ]] && return 0
        [[ $(( now - _THERMAL_WSL_LAST )) -lt 4 ]] && return 0
    fi
    _THERMAL_WSL_LAST="$now"

    local out line
    out=$(powershell.exe -NoProfile -NonInteractive -Command "
        foreach (\$ns in @('root/LibreHardwareMonitor','root/OpenHardwareMonitor')) {
            \$s = Get-CimInstance -Namespace \$ns -ClassName Sensor -ErrorAction SilentlyContinue | Where-Object { \$_.SensorType -in @('Temperature','Fan') }
            if (\$s) {
                foreach (\$x in \$s) { Write-Output ('OHM|' + \$x.SensorType + '|' + \$x.Name + '|' + [int][Math]::Round(\$x.Value)) }
                break
            }
        }
        Get-CimInstance Win32_TemperatureProbe -ErrorAction SilentlyContinue | ForEach-Object {
            \$v = if (\$null -ne \$_.CurrentReading) { ([int]\$_.CurrentReading / 10).ToString() + 'C' } else { 'Protected' }
            Write-Output ('PROBE|' + \$_.Description.Trim() + '|' + \$_.Status + '|' + \$v)
        }
        Get-CimInstance Win32_Fan -ErrorAction SilentlyContinue | ForEach-Object {
            Write-Output ('FAN|' + \$_.Name.Trim() + '|' + \$_.Status)
        }
    " 2>/dev/null | tr -d '\r' || true)

    THERMAL_PROBE_NAMES=(); THERMAL_PROBE_STATUS=(); THERMAL_PROBE_VALS=()
    THERMAL_HOST_PROBES=""; THERMAL_HOST_FANS=""
    local max_cpu=0 found_cpu=0

    while IFS= read -r line; do
        [[ -z "$line" ]] && continue
        IFS='|' read -r kind a b c <<< "$line"
        case "$kind" in
            OHM)
                _THERMAL_HAS_OHM=1
                if [[ "$a" == "Temperature" && "$c" =~ ^-?[0-9]+$ ]]; then
                    THERMAL_NAMES+=("$b"); THERMAL_TEMPS+=("$c")
                    if [[ "$b" =~ (CPU|Package|Core) && $c -gt $max_cpu ]]; then max_cpu="$c"; found_cpu=1
                    elif [[ $found_cpu -eq 0 && $c -gt $max_cpu ]]; then max_cpu="$c"; fi
                elif [[ "$a" == "Fan" && "$c" =~ ^[0-9]+$ ]]; then
                    THERMAL_FAN_NAMES+=("$b"); THERMAL_FAN_RPM+=("$c")
                fi ;;
            PROBE)
                THERMAL_PROBE_NAMES+=("$a"); THERMAL_PROBE_STATUS+=("$b"); THERMAL_PROBE_VALS+=("$c")
                THERMAL_HOST_PROBES="${THERMAL_HOST_PROBES:+${THERMAL_HOST_PROBES}, }${a} [${b}]" ;;
            FAN)
                THERMAL_HOST_FANS="${THERMAL_HOST_FANS:+${THERMAL_HOST_FANS}, }${a} [${b}]" ;;
        esac
    done <<< "$out"

    [[ $max_cpu -gt 0 ]] && THERMAL_CPU_TEMP="$max_cpu"
    _thermal_finalize_stats
}

thermal_collect() {
    local sys_root="${1:-/sys}"
    THERMAL_NAMES=(); THERMAL_TEMPS=(); THERMAL_FAN_NAMES=(); THERMAL_FAN_RPM=()
    THERMAL_CPU_TEMP="N/A"; THERMAL_AVG_TEMP="N/A"; THERMAL_MAX_TEMP="N/A"
    THERMAL_COUNT=0; THERMAL_FAN_COUNT=0; THERMAL_STATUS="UNAVAILABLE"

    local max_cpu=0 found_cpu=0 d tz hw ti fi_path
    local -a dirs=()

    if [[ -d "$sys_root/class/thermal" ]]; then
        while IFS= read -r -d '' d; do dirs+=("$d"); done < <(find "$sys_root/class/thermal" -maxdepth 1 -name "thermal_zone*" -print0 2>/dev/null || true)
        for tz in "${dirs[@]}"; do
            [[ -r "$tz/temp" ]] || continue
            local raw_t; raw_t=$(cat "$tz/temp" 2>/dev/null || echo 0)
            if [[ "$raw_t" =~ ^[0-9]+$ && $raw_t -gt 0 ]]; then
                local temp_c=$(( raw_t / 1000 )) tname="thermal_zone"
                [[ -r "$tz/type" ]] && tname=$(head -n 1 "$tz/type" 2>/dev/null || echo "thermal_zone")
                THERMAL_NAMES+=("$tname"); THERMAL_TEMPS+=("$temp_c")
                if [[ "$tname" =~ (cpu|pkg|core|x86) && $temp_c -gt $max_cpu ]]; then max_cpu="$temp_c"; found_cpu=1
                elif [[ $found_cpu -eq 0 && $temp_c -gt $max_cpu ]]; then max_cpu="$temp_c"; fi
            fi
        done
    fi

    if [[ -d "$sys_root/class/hwmon" ]]; then
        dirs=()
        while IFS= read -r -d '' d; do dirs+=("$d"); done < <(find "$sys_root/class/hwmon" -maxdepth 1 -name "hwmon*" -print0 2>/dev/null || true)
        for hw in "${dirs[@]}"; do
            local hw_name="hwmon"
            [[ -r "$hw/name" ]] && hw_name=$(head -n 1 "$hw/name" 2>/dev/null || echo "hwmon")
            local -a inputs=()
            while IFS= read -r -d '' ti; do inputs+=("$ti"); done < <(find "$hw" -maxdepth 1 -name "temp*_input" -print0 2>/dev/null || true)
            for ti in "${inputs[@]}"; do
                local raw_t; raw_t=$(cat "$ti" 2>/dev/null || echo 0)
                if [[ "$raw_t" =~ ^[0-9]+$ && $raw_t -gt 0 ]]; then
                    local temp_c=$(( raw_t / 1000 )) label; label=$(_thermal_read_label "$ti" "$hw_name")
                    THERMAL_NAMES+=("$label"); THERMAL_TEMPS+=("$temp_c")
                    if [[ "$label" =~ (Package|Core|CPU|x86) && $temp_c -gt $max_cpu ]]; then max_cpu="$temp_c"; found_cpu=1
                    elif [[ $found_cpu -eq 0 && $temp_c -gt $max_cpu ]]; then max_cpu="$temp_c"; fi
                fi
            done

            inputs=()
            while IFS= read -r -d '' fi_path; do inputs+=("$fi_path"); done < <(find "$hw" -maxdepth 1 -name "fan*_input" -print0 2>/dev/null || true)
            for fi_path in "${inputs[@]}"; do
                local rpm; rpm=$(cat "$fi_path" 2>/dev/null || echo 0)
                [[ "$rpm" =~ ^[0-9]+$ ]] && { THERMAL_FAN_NAMES+=("$(_thermal_read_label "$fi_path" "${hw_name} Fan")"); THERMAL_FAN_RPM+=("$rpm"); }
            done
        done
    fi

    [[ $max_cpu -gt 0 ]] && THERMAL_CPU_TEMP="$max_cpu"
    _thermal_finalize_stats

    if [[ $THERMAL_COUNT -eq 0 && "$sys_root" == "/sys" && -f "/proc/version" ]] && grep -qi "microsoft" /proc/version 2>/dev/null; then
        _thermal_collect_wsl_host
    fi
}
