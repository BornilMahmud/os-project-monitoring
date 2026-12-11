#!/usr/bin/env bash
# ui/dashboard.sh - Compact, Flicker-Free Terminal UI Dashboard & 10 Hardware Views

_ui_box_line() {
    local rendered plain="" rest pad
    printf -v rendered "%b" "$1"
    rest="$rendered"
    while [[ "$rest" =~ ^([^$'\033']*)$'\033'\[[0-9\;]*m(.*)$ ]]; do
        plain="${plain}${BASH_REMATCH[1]}"
        rest="${BASH_REMATCH[2]}"
    done
    plain="${plain}${rest}"
    pad=$(( BOX_WIDTH - 2 - ${#plain} ))
    [[ $pad -lt 0 ]] && pad=0
    printf "%b%s%*s%b│%b\n" "$C_BORDER│$C_RESET" "$rendered" "$pad" "" "$C_BORDER" "$C_RESET"
}

dashboard_render_header() {
    local w="$BOX_WIDTH" fill_top=$(( BOX_WIDTH - 46 ))
    [[ $fill_top -lt 2 ]] && fill_top=2
    local badge="${C_GOOD}[LIVE]${C_RESET}"
    [[ "$UI_PAUSED" == "true" ]] && badge="${C_WARN}[PAUSED]${C_RESET}"

    echo -e "${C_BORDER}╭─ ${C_PRIMARY}${C_BOLD}SMD-TUI 2.0${C_RESET} ${C_MUTED}• Linux Hardware Intelligence${C_RESET} ${C_BORDER}$(ui_repeat "─" "$fill_top")╮${C_RESET}"
    _ui_box_line " ${C_TEXT}Host: $(ui_format_str "$SYS_HOSTNAME" 12)${C_RESET} ${C_MUTED}OS: $(ui_format_str "$SYS_DISTRO_PRETTY" 18)${C_RESET} ${C_MUTED}Up: $(ui_format_str "$SYS_UPTIME_PRETTY" 12)${C_RESET} ${badge}"
    echo -e "${C_BORDER}├$(ui_repeat "─" $(( w - 2 )))┤${C_RESET}"
}

dashboard_render_tabs() {
    local w="$BOX_WIDTH" line=" " i
    local -a labels=("Over" "CPU" "RAM" "Procs" "Temp" "Disk" "Net" "Batt" "Alerts" "Cfg")
    for i in "${!labels[@]}"; do
        local n=$(( i + 1 )) key=$(( i + 1 )) tname="${labels[$i]}"
        [[ $n -eq 10 ]] && key="0"
        if [[ $n -eq $UI_CURRENT_TAB ]]; then
            line="${line}${C_PRIMARY}${C_REV}${C_BOLD}${key}:${tname}${C_RESET} "
        else
            line="${line}${C_MUTED}${key}:${tname}${C_RESET} "
        fi
    done
    _ui_box_line "$line"
    echo -e "${C_BORDER}├$(ui_repeat "─" $(( w - 2 )))┤${C_RESET}"
}

render_view_overview() {
    local max_m=$(( BOX_WIDTH - 44 ))
    echo -e "  ${C_CARD_HEAD}┌─ [ ENVIRONMENT & HOST IDENTITY ]${C_RESET}"
    if [[ "$SYS_IS_WSL" == "true" ]]; then
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Host :${C_RESET} ${C_TEXT}Windows${C_RESET} ${C_DIM}(Up: ${SYS_HOST_UPTIME} | RAM: ${SYS_HOST_RAM_GB})${C_RESET} ${C_PRIMARY}$(ui_format_str "$SYS_HOST_GPU" "$(( BOX_WIDTH - 52 ))")${C_RESET}"
    fi
    echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Guest:${C_RESET} ${C_TEXT}${SYS_DISTRO_PRETTY}${C_RESET} ${C_DIM}(${SYS_KERNEL} ${SYS_ARCH}) • ${SYS_VIRT_TYPE}${C_RESET}"

    echo -e "  ${C_CARD_HEAD}┌─ [ PROCESSOR & MEMORY LOAD ]${C_RESET}"
    echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}CPU Utilization :${C_RESET} ${C_PRIMARY}$(render_gauge_bar "$CPU_USAGE_TOTAL" 20 "$CFG_GRAPH_STYLE")${C_RESET}  ${C_DIM}$(ui_format_str "$CPU_INFO_MODEL" "$max_m")${C_RESET}"
    echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Memory Load     :${C_RESET} ${C_ACCENT}$(render_gauge_bar "$MEM_USAGE_PERCENT" 20 "$CFG_GRAPH_STYLE")${C_RESET}  ${C_DIM}$(format_bytes $(( MEM_USED_KB * 1024 ))) / $(format_bytes $(( MEM_TOTAL_KB * 1024 )))${C_RESET}"

    echo -e "  ${C_CARD_HEAD}┌─ [ REAL-TIME I/O & NETWORK THROUGHPUT ]${C_RESET}"
    printf "  ${C_BORDER}│${C_RESET}  ${C_MUTED}%-16s:${C_RESET} ${C_GOOD}%-18s${C_RESET} ${C_MUTED}%-18s:${C_RESET} ${C_GOOD}%s${C_RESET}\n" \
        "Storage Read" "$(format_speed "$STORAGE_TOTAL_READ_BPS")" "Network Download" "$(format_speed "$NET_TOTAL_RX_BPS")"
    printf "  ${C_BORDER}│${C_RESET}  ${C_MUTED}%-16s:${C_RESET} ${C_WARN}%-18s${C_RESET} ${C_MUTED}%-18s:${C_RESET} ${C_WARN}%s${C_RESET}\n" \
        "Storage Write" "$(format_speed "$STORAGE_TOTAL_WRITE_BPS")" "Network Upload" "$(format_speed "$NET_TOTAL_TX_BPS")"

    echo -e "  ${C_CARD_HEAD}┌─ [ HARDWARE STATUS & HEALTH ]${C_RESET}"
    if [[ "$THERMAL_STATUS" == "OK" ]]; then
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Thermals        :${C_RESET} ${C_WARN}CPU ${THERMAL_CPU_TEMP}°C${C_RESET} ${C_DIM}(Avg: ${THERMAL_AVG_TEMP}°C | Max: ${THERMAL_MAX_TEMP}°C across ${THERMAL_COUNT} sensors)${C_RESET}"
    elif [[ -n "$THERMAL_HOST_PROBES" ]]; then
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Board Probes    :${C_RESET} ${C_TEXT}$(ui_format_str "$THERMAL_HOST_PROBES" "$(( BOX_WIDTH - 24 ))")${C_RESET}"
    else
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Thermals        :${C_RESET} ${C_DIM}N/A (Virtualized / no ACPI thermal zones)${C_RESET}"
    fi
    if [[ "$BATTERY_PRESENT" == "true" ]]; then
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Power Source    :${C_RESET} ${C_GOOD}Battery ${BATTERY_PERCENT}%${C_RESET} (${BATTERY_STATUS}, ${BATTERY_NAME})"
    else
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Power Source    :${C_RESET} ${C_TEXT}Desktop PC / AC Mains Power${C_RESET}"
    fi
    if [[ $ALERTS_ACTIVE_COUNT -gt 0 ]]; then
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_CRIT}${C_BOLD}! ALERTS (${ALERTS_ACTIVE_COUNT}):${C_RESET} ${C_CRIT}$(ui_format_str "${ALERT_ACTIVE_MSGS[0]}" "$(( BOX_WIDTH - 20 ))")${C_RESET}"
    else
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}System Status   :${C_RESET} ${C_GOOD}● Healthy (All metrics within limits)${C_RESET}"
    fi
}

render_view_cpu() {
    echo -e "  ${C_CARD_HEAD}┌─ [ PROCESSOR HARDWARE SPECIFICATIONS ]${C_RESET}"
    echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Model / Arch    :${C_RESET} ${C_TEXT}${C_BOLD}$(ui_format_str "$CPU_INFO_MODEL" 42)${C_RESET} ${C_GOOD}(${CPU_INFO_PHYSICAL_CORES}C/${CPU_INFO_LOGICAL_CORES}T @ ${CPU_INFO_MHZ} MHz)${C_RESET}"
    echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Load / Tasks    :${C_RESET} ${C_TEXT}$CPU_LOAD_1M${C_RESET} (1m) ${C_TEXT}$CPU_LOAD_5M${C_RESET} (5m) ${C_TEXT}$CPU_LOAD_15M${C_RESET} (15m) | ${C_TEXT}$CPU_LOAD_RUNNABLE running / $CPU_LOAD_TOTAL_PROCS total${C_RESET}"

    local series=($(history_get_series "cpu"))
    render_trend_chart 4 48 100 "CPU Utilization % History" "${series[@]}"
    echo -e "  ${C_CARD_HEAD}┌─ [ PER-CORE REAL-TIME LOAD ]${C_RESET}"
    local i
    for i in "${!CPU_USAGE_CORES[@]}"; do
        printf "  Core %-2d: %b  " "$i" "$(render_gauge_bar "${CPU_USAGE_CORES[$i]}" 8 "$CFG_GRAPH_STYLE")"
        [[ $(( (i + 1) % 4 )) -eq 0 ]] && echo ""
    done
    [[ $(( ${#CPU_USAGE_CORES[@]} % 4 )) -ne 0 ]] && echo ""
}

render_view_memory() {
    echo ""
    echo -e "  ${C_CARD_HEAD}┌─ [ MEMORY ALLOCATION & BREAKDOWN ]${C_RESET}"
    if [[ "$SYS_IS_WSL" == "true" ]]; then
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Host Machine RAM :${C_RESET} ${C_TEXT}${C_BOLD}$SYS_HOST_RAM_GB Total Physical PC Memory${C_RESET}"
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Linux Guest RAM  :${C_RESET} ${C_TEXT}$(format_bytes $(( MEM_TOTAL_KB * 1024 )))${C_RESET} ${C_DIM}(Allocated by Hyper-V)${C_RESET}"
    else
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Total System RAM :${C_RESET} ${C_TEXT}$(format_bytes $(( MEM_TOTAL_KB * 1024 )))${C_RESET}"
    fi
    echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Used / Avail     :${C_RESET} ${C_WARN}$(format_bytes $(( MEM_USED_KB * 1024 ))) (${MEM_USAGE_PERCENT}%)${C_RESET} / ${C_GOOD}$(format_bytes $(( MEM_AVAIL_KB * 1024 )))${C_RESET}"
    echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Free / Cache     :${C_RESET} ${C_TEXT}$(format_bytes $(( MEM_FREE_KB * 1024 )))${C_RESET} / $(format_bytes $(( (MEM_BUFFERS_KB + MEM_CACHED_KB) * 1024 )))"
    if [[ $MEM_SWAP_TOTAL_KB -gt 0 ]]; then
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Swap Usage       :${C_RESET} ${C_TEXT}$(format_bytes $(( MEM_SWAP_USED_KB * 1024 ))) / $(format_bytes $(( MEM_SWAP_TOTAL_KB * 1024 ))) (${MEM_SWAP_PERCENT}%)${C_RESET}\n"
    else
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Swap Usage       :${C_RESET} ${C_DIM}None / Disabled${C_RESET}\n"
    fi
    local series=($(history_get_series "mem"))
    render_trend_chart 4 48 100 "RAM Consumption % History" "${series[@]}"
}

render_view_processes() {
    local start="$NAV_SCROLL_OFFSET" total="${#PROC_CPU_PID[@]}" i
    echo -e "  ${C_CARD_HEAD}┌─ [ LINUX SUBSYSTEM: TOP CPU & MEMORY PROCESSES ]${C_RESET}  ${C_DIM}(Scroll: Up/Down or j/k | Offset: $NAV_SCROLL_OFFSET)${C_RESET}"
    printf "  ${C_BOLD}%-7s %-10s %-6s %-6s %-16s | %-7s %-6s %-6s %s${C_RESET}\n" "PID" "USER" "%CPU" "%MEM" "TOP CPU CMD" "PID" "%MEM" "%CPU" "TOP MEM CMD"
    echo -e "  ${C_BORDER}$(ui_repeat "─" $(( BOX_WIDTH - 4 )))${C_RESET}"
    local end=$(( start + 6 ))
    for ((i=start; i<end && i<total; i++)); do
        printf "  %-7s %-10s ${C_PRIMARY}%-6s${C_RESET} %-6s %-16s | %-7s ${C_ACCENT}%-6s${C_RESET} %-6s %s\n" \
            "${PROC_CPU_PID[$i]}" "$(ui_format_str "${PROC_CPU_USER[$i]}" 10)" "${PROC_CPU_PCT[$i]}%" "${PROC_CPU_MEM[$i]}%" "$(ui_format_str "${PROC_CPU_COMM[$i]}" 16)" \
            "${PROC_MEM_PID[$i]:--}" "${PROC_MEM_MEM[$i]:-0}%" "${PROC_MEM_PCT[$i]:-0}%" "$(ui_format_str "${PROC_MEM_COMM[$i]:--}" 16)"
    done

    if [[ "${SYS_IS_WSL:-false}" == "true" && ${#PROC_HOST_LINE[@]} -gt 0 ]]; then
        echo -e "  ${C_CARD_HEAD}┌─ [ WINDOWS HOST: TOP MEMORY PROCESSES ]${C_RESET}"
        printf "  ${C_BOLD}%-7s %-22s %10s  %8s${C_RESET}\n" "PID" "PROCESS" "MEMORY" "CPU TIME"
        local line
        for line in "${PROC_HOST_LINE[@]}"; do echo "  $line"; done
    fi
}

render_view_thermals() {
    echo -e "  ${C_CARD_HEAD}┌─ [ MOTHERBOARD TEMPERATURE SENSORS & FANS ]${C_RESET}"
    if [[ "$THERMAL_STATUS" == "OK" ]]; then
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Summary          :${C_RESET} CPU ${C_WARN}${THERMAL_CPU_TEMP}°C${C_RESET} | Avg ${C_TEXT}${THERMAL_AVG_TEMP}°C${C_RESET} | Max ${C_CRIT}${THERMAL_MAX_TEMP}°C${C_RESET} (${THERMAL_COUNT} sensors, ${THERMAL_FAN_COUNT} fans)"
        printf "  ${C_BOLD}%-32s %-10s${C_RESET}\n" "SENSOR" "TEMP"
        local i
        for i in "${!THERMAL_NAMES[@]}"; do
            printf "  %-32s ${C_WARN}%s°C${C_RESET}\n" "$(ui_format_str "${THERMAL_NAMES[$i]}" 32)" "${THERMAL_TEMPS[$i]}"
        done
        for i in "${!THERMAL_FAN_NAMES[@]}"; do
            printf "  %-32s ${C_GOOD}%s RPM${C_RESET}\n" "$(ui_format_str "${THERMAL_FAN_NAMES[$i]}" 32)" "${THERMAL_FAN_RPM[$i]}"
        done
    elif [[ ${#THERMAL_PROBE_NAMES[@]} -gt 0 ]]; then
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}SMBIOS Probes    :${C_RESET} ${C_TEXT}${#THERMAL_PROBE_NAMES[@]} motherboard sensors discovered${C_RESET} ${C_DIM}(Avg/Max °C unavailable: OS blocks unprivileged EC/ACPI reads)${C_RESET}"
        printf "  ${C_BOLD}%-20s %-12s %-18s${C_RESET}\n" "BOARD SENSOR" "STATUS" "TEMPERATURE"
        local i
        for i in "${!THERMAL_PROBE_NAMES[@]}"; do
            printf "  %-20s ${C_GOOD}%-12s${C_RESET} ${C_DIM}%s${C_RESET}\n" \
                "${THERMAL_PROBE_NAMES[$i]}" "${THERMAL_PROBE_STATUS[$i]}" "${THERMAL_PROBE_VALS[$i]}"
        done
        [[ -n "$THERMAL_HOST_FANS" ]] && echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Cooling Devices  :${C_RESET} ${C_GOOD}${THERMAL_HOST_FANS}${C_RESET}"
        echo -e "  ${C_DIM}  Tip: Run LibreHardwareMonitor on Windows (or boot native Linux) to expose live °C per motherboard probe.${C_RESET}"
    else
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Thermal Status   :${C_RESET} ${C_DIM}N/A (${SYS_VIRT_TYPE}; no thermal sensors exposed)${C_RESET}"
    fi
}

render_view_storage() {
    echo -e "  ${C_CARD_HEAD}┌─ [ STORAGE DISK THROUGHPUT ]${C_RESET}"
    printf "  ${C_BORDER}│${C_RESET}  ${C_MUTED}%-16s:${C_RESET} ${C_GOOD}%-18s${C_RESET} ${C_MUTED}%-16s:${C_RESET} ${C_WARN}%s${C_RESET}\n" \
        "Disk Read I/O" "$(format_speed "$STORAGE_TOTAL_READ_BPS")" "Disk Write I/O" "$(format_speed "$STORAGE_TOTAL_WRITE_BPS")"
    echo -e "  ${C_CARD_HEAD}┌─ [ MOUNTED STORAGE VOLUMES & HOST DRIVES ]${C_RESET}"
    printf "  ${C_BOLD}%-16s %-12s %-12s %-20s %s${C_RESET}\n" "Device / Drive" "Capacity" "Used Space" "Usage Gauge" "Mountpoint"
    echo -e "  ${C_BORDER}$(ui_repeat "─" 76)${C_RESET}"
    local i
    for i in "${!STORAGE_FS_MOUNT[@]}"; do
        printf "  %-16s %-12s %-12s %-20b %s\n" "${STORAGE_FS_DEVICE[$i]}" \
            "$(format_bytes $(( ${STORAGE_FS_SIZE_KB[$i]} * 1024 )))" "$(format_bytes $(( ${STORAGE_FS_USED_KB[$i]} * 1024 )))" \
            "$(render_gauge_bar "${STORAGE_FS_PERCENT[$i]}" 10 "$CFG_GRAPH_STYLE")" "${STORAGE_FS_MOUNT[$i]}"
    done
}

render_view_network() {
    echo -e "  ${C_CARD_HEAD}┌─ [ NETWORK AGGREGATE BANDWIDTH ]${C_RESET}"
    printf "  ${C_BORDER}│${C_RESET}  ${C_MUTED}%-16s:${C_RESET} ${C_GOOD}%-18s${C_RESET} ${C_MUTED}%-16s:${C_RESET} ${C_WARN}%s${C_RESET}\n" \
        "Total Download" "$(format_speed "$NET_TOTAL_RX_BPS")" "Total Upload" "$(format_speed "$NET_TOTAL_TX_BPS")"
    echo -e "  ${C_CARD_HEAD}┌─ [ NETWORK INTERFACE STATUS & THROUGHPUT ]${C_RESET}"
    printf "  ${C_BOLD}%-12s %-8s %-16s %-16s %s${C_RESET}\n" "Interface" "State" "Rx Speed" "Tx Speed" "Total Rx / Tx"
    echo -e "  ${C_BORDER}$(ui_repeat "─" 76)${C_RESET}"
    local i
    for i in "${!NET_IFACES[@]}"; do
        local st_col=$([[ "${NET_IFACE_STATUS[$i]}" == "UP" ]] && echo "$C_GOOD" || echo "$C_MUTED")
        printf "  %-12s ${st_col}%-8s${C_RESET} %-16s %-16s %s / %s\n" "${NET_IFACES[$i]}" "[${NET_IFACE_STATUS[$i]}]" \
            "$(format_speed "${NET_IFACE_RX_BPS[$i]}")" "$(format_speed "${NET_IFACE_TX_BPS[$i]}")" \
            "$(format_bytes "${NET_IFACE_TOTAL_RX[$i]}")" "$(format_bytes "${NET_IFACE_TOTAL_TX[$i]}")"
    done
}

render_view_battery() {
    echo -e "  ${C_CARD_HEAD}┌─ [ POWER SUPPLY & BATTERY TELEMETRY ]${C_RESET}"
    if [[ "$BATTERY_PRESENT" == "true" ]]; then
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Battery Device   :${C_RESET} ${C_TEXT}${C_BOLD}$BATTERY_NAME${C_RESET} (${BATTERY_TECH})"
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Charge Level     :${C_RESET} ${C_GOOD}$(render_gauge_bar "$BATTERY_PERCENT" 20 "$CFG_GRAPH_STYLE")${C_RESET}"
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Power State      :${C_RESET} ${C_BOLD}$BATTERY_STATUS${C_RESET} | Health: ${C_GOOD}$BATTERY_HEALTH${C_RESET}"
        [[ "$BATTERY_RUNTIME" != "N/A" ]] && echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Est. Runtime     :${C_RESET} ${C_TEXT}$BATTERY_RUNTIME${C_RESET} | Design Voltage: ${C_TEXT}$BATTERY_VOLTAGE${C_RESET}"
        [[ "$BATTERY_POWER_W" != "0.0" ]] && echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Power Draw       :${C_RESET} ${BATTERY_POWER_W} W"
    else
        echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Power Source     :${C_RESET} ${C_TEXT}Desktop PC / AC Mains Power${C_RESET} ${C_DIM}(No battery detected)${C_RESET}"
    fi
}

render_view_alerts() {
    echo -e "  ${C_CARD_HEAD}┌─ [ INFORMATIONAL THRESHOLD ALERTS ]${C_RESET}  ${C_DIM}(Latest 12 | Strictly read-only)${C_RESET}"
    if [[ ${#ALERT_TIME[@]} -eq 0 ]]; then
        echo -e "  ${C_GOOD}● No active alerts. All monitored subsystems operating normally.${C_RESET}"
    else
        printf "  ${C_BOLD}%-10s %-10s %-8s %-8s %-8s %s${C_RESET}\n" "TIME" "LEVEL" "METRIC" "VALUE" "THRESH" "MESSAGE"
        echo -e "  ${C_BORDER}$(ui_repeat "─" 76)${C_RESET}"
        local total="${#ALERT_TIME[@]}" start=0 i
        [[ $total -gt 12 ]] && start=$(( total - 12 ))
        for ((i=start; i<total; i++)); do
            local lvl_col=$([[ "${ALERT_LEVEL[$i]}" == "CRITICAL" ]] && echo "$C_CRIT" || echo "$C_WARN")
            printf "  %-10s ${lvl_col}%-10s${C_RESET} %-8s %-8s %-8s %s\n" \
                "${ALERT_TIME[$i]}" "[${ALERT_LEVEL[$i]}]" "${ALERT_METRIC[$i]}" "${ALERT_VALUE[$i]}" "${ALERT_THRESHOLD[$i]}" "${ALERT_MESSAGE[$i]}"
        done
    fi
}

render_view_settings() {
    echo -e "  ${C_CARD_HEAD}┌─ [ SMD-TUI 2.0 CONFIGURATION & XDG PATHS ]${C_RESET}"
    echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Refresh / Theme  :${C_RESET} ${C_TEXT}${CFG_REFRESH_INTERVAL}s | ${CFG_THEME} | Graph: ${CFG_GRAPH_STYLE} | Retention: ${CFG_HISTORY_RETENTION}${C_RESET}"
    echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Alert Thresholds :${C_RESET} CPU: ${CFG_CPU_ALERT_THRESHOLD}% | RAM: ${CFG_MEM_ALERT_THRESHOLD}% | Temp: ${CFG_TEMP_ALERT_THRESHOLD}°C | Disk: ${CFG_DISK_ALERT_THRESHOLD}%"
    echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}Config File      :${C_RESET} ${C_TEXT}${SMD_CONFIG_DIR}/config.conf${C_RESET}"
    echo -e "  ${C_BORDER}│${C_RESET}  ${C_MUTED}HTML / CSV Paths :${C_RESET} ${C_PRIMARY}${SMD_REPORT_DIR}/*.html${C_RESET} | ${C_TEXT}${SMD_EXPORT_DIR}/*.csv${C_RESET}"
}

dashboard_render_help() {
    echo -e "  ${C_CARD_HEAD}┌─ [ KEYBOARD SHORTCUTS & NAVIGATION ]${C_RESET}"
    echo -e "  ${C_BORDER}│${C_RESET}  ${C_PRIMARY}${C_BOLD}1 - 9, 0${C_RESET}     : Switch tabs (1:Over .. 5:Temp .. 8:Batt .. 0:Cfg)"
    echo -e "  ${C_BORDER}│${C_RESET}  ${C_PRIMARY}${C_BOLD}Tab / Arrows${C_RESET} : Switch tabs | ${C_PRIMARY}${C_BOLD}Up/Down, j/k${C_RESET} : Scroll processes"
    echo -e "  ${C_BORDER}│${C_RESET}  ${C_PRIMARY}${C_BOLD}P / R / E${C_RESET}    : Pause/Resume | Force Refresh | Export HTML + TXT + CSV"
    echo -e "  ${C_BORDER}│${C_RESET}  ${C_PRIMARY}${C_BOLD}H or ? / Q${C_RESET}   : Toggle Help | Cleanly Quit & Restore Terminal"
}

dashboard_render_footer() {
    local w="$BOX_WIDTH"
    echo -e "${C_BORDER}├$(ui_repeat "─" $(( w - 2 )))┤${C_RESET}"
    _ui_box_line " ${C_MUTED}[1-9,0] Tabs • [Arrows] Nav • [P]ause • [R]efresh • ${C_PRIMARY}[E]xport${C_RESET} ${C_MUTED}• [Q]uit${C_RESET}"
    echo -e "${C_BORDER}╰$(ui_repeat "─" $(( w - 2 )))╯${C_RESET}"
}

dashboard_draw() {
    ui_get_term_size
    local frame
    frame=$(
        dashboard_render_header
        dashboard_render_tabs
        if [[ "$UI_SHOW_HELP" == "true" ]]; then
            dashboard_render_help
        else
            case "$UI_CURRENT_TAB" in
                1) render_view_overview ;;
                2) render_view_cpu ;;
                3) render_view_memory ;;
                4) render_view_processes ;;
                5) render_view_thermals ;;
                6) render_view_storage ;;
                7) render_view_network ;;
                8) render_view_battery ;;
                9) render_view_alerts ;;
                10) render_view_settings ;;
            esac
        fi
        dashboard_render_footer
    )
    printf "\033[?2026h\033[1;1H%s\033[K\033[J\033[?2026l" "${frame//$'\n'/$'\033[K\n'}"
}
