#!/usr/bin/env bash
# app.sh - SMD-TUI 2.0 Main Controller & Interactive Linux Hardware Monitor
set -euo pipefail

if [[ "${BASH_VERSINFO[0]:-0}" -lt 5 ]]; then
    echo "Error: SMD-TUI 2.0 requires GNU Bash 5.0+ (detected: ${BASH_VERSION:-unknown})." >&2
    exit 1
fi

APP_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
APP_VERSION="2.0.0"

for _mod in \
    core/calculations.sh config/loader.sh core/history.sh core/alerts.sh core/export.sh \
    collectors/cpu.sh collectors/memory.sh collectors/storage.sh collectors/network.sh \
    collectors/system.sh collectors/thermals.sh collectors/battery.sh collectors/processes.sh \
    ui/components.sh ui/graphs.sh ui/navigation.sh ui/input.sh ui/dashboard.sh; do
    source "$APP_DIR/$_mod"
done

cleanup_and_exit() { trap - EXIT INT TERM HUP; ui_restore_term; exit 0; }
handle_resize() { ui_get_term_size; tput clear 2>/dev/null || printf "\033[2J"; dashboard_draw; }

show_help() {
    cat << 'EOF'
SMD-TUI 2.0 - Linux Hardware Intelligence & Interactive Terminal Monitor
Usage: ./app.sh [OPTIONS]

Options:
  -h, --help               Show usage guide
  -v, --version            Show version information
  -c, --config <file>      Use custom configuration file
  -i, --interval <sec>     Override refresh interval (1-3600s)
  -t, --theme <name>       Theme: default, cyan, green, amber, monochrome
  --check-deps             Check required and recommended utilities
  --export-html [file]     Generate HTML report and exit
  --export-report [file]   Generate plain-text report and exit
  --export-csv [file]      Export CSV metrics row and exit
EOF
}

check_dependencies() {
    echo "=================================================="
    echo "SMD-TUI 2.0 Dependency Check"
    echo "=================================================="
    local cmd
    echo "Required core utilities:"
    for cmd in bash tput date ps df uname; do
        command -v "$cmd" >/dev/null 2>&1 && echo "  ✓ $cmd : Found ($(command -v "$cmd"))" || echo "  ✗ $cmd : MISSING"
    done
    echo -e "\nRecommended / optional utilities:"
    for cmd in ip free lscpu sensors; do
        command -v "$cmd" >/dev/null 2>&1 && echo "  ✓ $cmd : Found ($(command -v "$cmd"))" || echo "  - $cmd : Not installed (fallbacks active)"
    done
    echo "=================================================="
}

_collect_and_record() {
    local collect_procs="${1:-false}"
    system_collect_uptime; cpu_collect; mem_collect; storage_collect; network_collect; thermal_collect; battery_collect
    if [[ "$collect_procs" == "true" ]]; then
        process_collect 25
        process_collect_host
    fi
    history_push "cpu" "$CPU_USAGE_TOTAL"
    history_push "mem" "$MEM_USAGE_PERCENT"
    [[ "$THERMAL_CPU_TEMP" =~ ^[0-9]+$ ]] && history_push "temp" "$THERMAL_CPU_TEMP"
    history_push "net_rx" "$NET_TOTAL_RX_BPS"; history_push "net_tx" "$NET_TOTAL_TX_BPS"
    history_push "disk_r" "$STORAGE_TOTAL_READ_BPS"; history_push "disk_w" "$STORAGE_TOTAL_WRITE_BPS"
}

main() {
    local custom_config="" override_interval="" override_theme=""
    local headless_html="" headless_report="" headless_csv=""

    while [[ $# -gt 0 ]]; do
        case "$1" in
            -h|--help) show_help; exit 0 ;;
            -v|--version) echo "SMD-TUI version $APP_VERSION"; exit 0 ;;
            --check-deps) check_dependencies; exit 0 ;;
            -c|--config) custom_config="${2:-}"; shift 2 ;;
            -i|--interval) override_interval="${2:-}"; shift 2 ;;
            -t|--theme) override_theme="${2:-}"; shift 2 ;;
            --export-html)   if [[ $# -gt 1 && ! "$2" =~ ^- ]]; then headless_html="$2"; shift 2; else headless_html="default"; shift; fi ;;
            --export-report) if [[ $# -gt 1 && ! "$2" =~ ^- ]]; then headless_report="$2"; shift 2; else headless_report="default"; shift; fi ;;
            --export-csv)    if [[ $# -gt 1 && ! "$2" =~ ^- ]]; then headless_csv="$2"; shift 2; else headless_csv="default"; shift; fi ;;
            *) echo "Unknown option: $1" >&2; show_help; exit 1 ;;
        esac
    done

    config_init "$APP_DIR/config/defaults.conf" "$custom_config"
    [[ -n "$override_interval" ]] && config_set_validated "REFRESH_INTERVAL" "$override_interval"
    [[ -n "$override_theme" ]] && config_set_validated "THEME" "$override_theme"

    if [[ -n "$headless_html" ]]; then
        echo "HTML system report generated: $(export_report_html "$([[ "$headless_html" != "default" ]] && echo "$headless_html" || true)")"
        exit 0
    fi
    if [[ -n "$headless_report" ]]; then
        echo "System report generated: $(export_report_txt "$([[ "$headless_report" != "default" ]] && echo "$headless_report" || true)")"
        exit 0
    fi
    if [[ -n "$headless_csv" ]]; then
        echo "Metrics CSV exported: $(export_metrics_csv "$([[ "$headless_csv" != "default" ]] && echo "$headless_csv" || true)")"
        exit 0
    fi

    history_init "$CFG_HISTORY_RETENTION"; alerts_init; nav_init; ui_theme_apply "$CFG_THEME"
    trap cleanup_and_exit EXIT INT TERM HUP
    trap handle_resize WINCH
    ui_init_term

    system_collect
    _collect_and_record true
    dashboard_draw

    local last_tick now elapsed
    last_tick=$(date +%s)

    while true; do
        ui_read_input 0.2
        case "$UI_ACTION" in
            QUIT) cleanup_and_exit ;;
            REDRAW|TAB_CHANGED|PAUSE)
                if [[ "$UI_ACTION" == "TAB_CHANGED" && "$UI_CURRENT_TAB" -eq 4 ]]; then
                    process_collect 25; process_collect_host
                fi
                dashboard_draw ;;
            EXPORT)
                local h_file; h_file=$(export_report_html "")
                export_report_txt "" >/dev/null; export_metrics_csv "" >/dev/null
                _add_alert "EXPORT" "INFO" "OK" "-" "Report exported: $(basename "$h_file") & exports/"
                dashboard_draw ;;
            REFRESH) last_tick=0 ;;
        esac

        now=$(date +%s)
        elapsed=$(( now - last_tick ))
        if [[ $elapsed -ge $CFG_REFRESH_INTERVAL && "$UI_PAUSED" == "false" ]]; then
            last_tick="$now"
            _collect_and_record "$([[ "$UI_CURRENT_TAB" -eq 4 ]] && echo true || echo false)"
            local max_disk=0 d_pct
            for d_pct in "${STORAGE_FS_PERCENT[@]}"; do [[ $d_pct -gt $max_disk ]] && max_disk="$d_pct"; done
            alerts_evaluate "$CPU_USAGE_TOTAL" "$MEM_USAGE_PERCENT" "$THERMAL_CPU_TEMP" "$max_disk"
            dashboard_draw
        fi
    done
}

main "$@"
