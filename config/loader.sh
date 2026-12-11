#!/usr/bin/env bash
# config/loader.sh - Injection-safe configuration parser and XDG setup (no source/eval)

CFG_REFRESH_INTERVAL=2
CFG_THEME="default"
CFG_CPU_ALERT_THRESHOLD=85
CFG_MEM_ALERT_THRESHOLD=90
CFG_TEMP_ALERT_THRESHOLD=80
CFG_DISK_ALERT_THRESHOLD=90
CFG_HISTORY_RETENTION=60
CFG_GRAPH_STYLE="blocks"
CFG_ENABLE_ALERTS="true"

smd_init_xdg() {
    export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
    export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
    export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

    SMD_CONFIG_DIR="$XDG_CONFIG_HOME/smd-tui"
    SMD_DATA_DIR="$XDG_DATA_HOME/smd-tui"
    SMD_STATE_DIR="$XDG_STATE_HOME/smd-tui"
    SMD_EXPORT_DIR="$SMD_DATA_DIR/exports"
    SMD_REPORT_DIR="$SMD_DATA_DIR/reports"

    mkdir -p "$SMD_CONFIG_DIR" "$SMD_DATA_DIR" "$SMD_STATE_DIR" "$SMD_EXPORT_DIR" "$SMD_REPORT_DIR" 2>/dev/null || true
}

_cfg_in_range() {
    [[ "$1" =~ ^[0-9]+$ ]] && [[ "$1" -ge "$2" && "$1" -le "$3" ]]
}

config_set_validated() {
    local key="$1" val="$2"
    [[ "$key" =~ ^[A-Z0-9_]+$ ]] || return 1
    [[ "$val" =~ [\;\|\&\`\$\(\)\<\>\{\}] ]] && return 1

    case "$key" in
        REFRESH_INTERVAL) _cfg_in_range "$val" 1 3600 && CFG_REFRESH_INTERVAL="$val" || true ;;
        CPU_ALERT_THRESHOLD) _cfg_in_range "$val" 1 100 && CFG_CPU_ALERT_THRESHOLD="$val" || true ;;
        MEM_ALERT_THRESHOLD) _cfg_in_range "$val" 1 100 && CFG_MEM_ALERT_THRESHOLD="$val" || true ;;
        TEMP_ALERT_THRESHOLD) _cfg_in_range "$val" 1 120 && CFG_TEMP_ALERT_THRESHOLD="$val" || true ;;
        DISK_ALERT_THRESHOLD) _cfg_in_range "$val" 1 100 && CFG_DISK_ALERT_THRESHOLD="$val" || true ;;
        HISTORY_RETENTION) _cfg_in_range "$val" 10 3600 && CFG_HISTORY_RETENTION="$val" || true ;;
        THEME)
            case "$val" in default|cyan|green|amber|monochrome) CFG_THEME="$val" ;; esac ;;
        GRAPH_STYLE)
            case "$val" in blocks|ascii) CFG_GRAPH_STYLE="$val" ;; esac ;;
        ENABLE_ALERTS)
            case "$val" in
                true|yes|1) CFG_ENABLE_ALERTS="true" ;;
                false|no|0) CFG_ENABLE_ALERTS="false" ;;
            esac ;;
    esac
}

config_load_file() {
    local file="$1"
    [[ -f "$file" && -r "$file" ]] || return 1

    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line#"${line%%[![:space:]]*}"}"
        line="${line%"${line##*[![:space:]]}"}"
        [[ -z "$line" || "$line" =~ ^# ]] && continue

        if [[ "$line" =~ ^([A-Za-z0-9_]+)[[:space:]]*=[[:space:]]*(.*)$ ]]; then
            local k="${BASH_REMATCH[1]}" v="${BASH_REMATCH[2]}"
            if [[ "$v" =~ ^\"(.*)\"$ ]] || [[ "$v" =~ ^\'(.*)\'$ ]]; then
                v="${BASH_REMATCH[1]}"
            fi
            config_set_validated "$k" "$v" || true
        fi
    done < "$file"
}

config_init() {
    local default_file="${1:-}" custom_file="${2:-}"
    smd_init_xdg
    [[ -n "$default_file" && -f "$default_file" ]] && config_load_file "$default_file"
    [[ -f "$XDG_CONFIG_HOME/smd-tui/config.conf" ]] && config_load_file "$XDG_CONFIG_HOME/smd-tui/config.conf"
    [[ -n "$custom_file" && -f "$custom_file" ]] && config_load_file "$custom_file" || true
}
