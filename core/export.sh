#!/usr/bin/env bash
# core/export.sh - HTML, plain-text, and CSV telemetry exporters (XDG-confined)

_export_prepare() {
    local target="$1" dir="$2" prefix="$3" ext="$4"
    if [[ -z "$target" ]]; then
        target="${dir}/${prefix}_$(date +%Y%m%d_%H%M%S).${ext}"
    fi
    mkdir -p "$(dirname "$target")" 2>/dev/null || true
    echo "$target"
}

_export_collect_all() {
    local proc_limit="${1:-15}"
    system_collect; cpu_collect; mem_collect; storage_collect
    network_collect; thermal_collect; battery_collect; process_collect "$proc_limit"
}

export_report_html() {
    local target
    target=$(_export_prepare "${1:-}" "$SMD_REPORT_DIR" "report" "html")
    _export_collect_all 15

    local gen_time cpu_pct mem_pct ram_tot ram_used ram_avail ram_free ram_cache
    gen_time="$(date +"%Y-%m-%d %H:%M:%S")"
    cpu_pct="${CPU_USAGE_TOTAL:-0}"
    mem_pct="${MEM_USAGE_PERCENT:-0}"
    ram_tot=$(format_bytes $(( MEM_TOTAL_KB * 1024 )))
    ram_used=$(format_bytes $(( MEM_USED_KB * 1024 )))
    ram_avail=$(format_bytes $(( MEM_AVAIL_KB * 1024 )))
    ram_free=$(format_bytes $(( MEM_FREE_KB * 1024 )))
    ram_cache=$(format_bytes $(( (MEM_BUFFERS_KB + MEM_CACHED_KB) * 1024 )))

    local swap_tot="None" swap_used="0 B" swap_pct=0
    if [[ $MEM_SWAP_TOTAL_KB -gt 0 ]]; then
        swap_tot=$(format_bytes $(( MEM_SWAP_TOTAL_KB * 1024 )))
        swap_used=$(format_bytes $(( MEM_SWAP_USED_KB * 1024 )))
        swap_pct="$MEM_SWAP_PERCENT"
    fi

    local disk_r disk_w net_rx net_tx status_col="#10b981" status_txt="ALL SYSTEMS HEALTHY"
    disk_r=$(format_speed "$STORAGE_TOTAL_READ_BPS")
    disk_w=$(format_speed "$STORAGE_TOTAL_WRITE_BPS")
    net_rx=$(format_speed "$NET_TOTAL_RX_BPS")
    net_tx=$(format_speed "$NET_TOTAL_TX_BPS")
    if [[ $cpu_pct -ge 85 || $mem_pct -ge 90 ]]; then
        status_col="#f59e0b"; status_txt="HIGH RESOURCE UTILIZATION"
    fi

    cat << EOF > "$target"
<!DOCTYPE html><html lang="en"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>SMD-TUI 2.0 - System Intelligence Report</title>
<style>
:root{--bg:#0a0f1d;--card:#131b2e;--sub:#19243d;--bd:#202e4d;--fg:#f1f5f9;--mut:#94a3b8;--pri:#06b6d4;--acc:#818cf8;--ok:#10b981;--warn:#f59e0b;--bad:#f43f5e}
*{box-sizing:border-box;margin:0;padding:0}body{background:var(--bg);color:var(--fg);font-family:system-ui,-apple-system,sans-serif;padding:24px;line-height:1.5}
.wrap{max-width:1180px;margin:0 auto}header,.ph{display:flex;justify-content:space-between;align-items:center;flex-wrap:wrap;gap:12px;border-bottom:1px solid var(--bd);padding-bottom:14px;margin-bottom:20px}
.badge{background:linear-gradient(135deg,#06b6d4,#3b82f6);color:#04101e;font-weight:800;padding:5px 10px;border-radius:6px;font-size:13px}
.pill,.btn{background:var(--card);border:1px solid var(--bd);color:var(--fg);padding:6px 12px;border-radius:999px;font-size:12px;font-weight:600}
.btn{border-radius:8px;cursor:pointer;background:var(--sub)}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(240px,1fr));gap:16px;margin-bottom:20px}
.grid2{display:grid;grid-template-columns:repeat(auto-fit,minmax(460px,1fr));gap:18px;margin-bottom:20px}
.card,.panel{background:var(--card);border:1px solid var(--bd);border-radius:12px;padding:18px;margin-bottom:20px}.grid .card,.grid2 .panel{margin-bottom:0}
.lbl{font-size:11px;text-transform:uppercase;color:var(--mut);font-weight:600}.val{font-size:28px;font-weight:700;font-family:monospace;margin:6px 0}
.sub{font-size:12px;color:var(--mut)}.bar{height:7px;background:rgba(255,255,255,.08);border-radius:99px;overflow:hidden;margin-top:10px}.fill{height:100%}
.kv{display:grid;grid-template-columns:repeat(auto-fit,minmax(190px,1fr));gap:10px 16px}.k{font-size:11px;color:var(--mut)}.v{font-size:13px;font-weight:600;font-family:monospace;word-break:break-word}
.cores{display:grid;grid-template-columns:repeat(auto-fit,minmax(90px,1fr));gap:8px;margin-top:12px}.core{background:var(--sub);padding:8px;border-radius:8px;text-align:center;font-family:monospace}
table{width:100%;border-collapse:collapse;font-size:13px;font-family:monospace}th,td{text-align:left;padding:8px 10px;border-bottom:1px solid rgba(255,255,255,.05)}th{color:var(--mut);font-size:11px;text-transform:uppercase}
footer{text-align:center;color:var(--mut);font-size:12px;padding-top:14px;border-top:1px solid var(--bd)}@media print{body{background:#fff;color:#000}.btn{display:none}.card,.panel{border:1px solid #ccc;background:#fff}}
</style></head><body><div class="wrap">
<header><div style="display:flex;align-items:center;gap:12px"><span class="badge">SMD-TUI 2.0</span><div><h2>Hardware Intelligence &amp; Telemetry Report</h2><div class="sub">Read-Only Linux Hardware Monitoring &bull; Generated ${gen_time}</div></div></div>
<div style="display:flex;gap:10px;align-items:center"><span class="pill"><span style="color:${status_col}">&#9679;</span> ${status_txt}</span><button class="btn" onclick="window.print()">Print / Save PDF</button></div></header>
<div class="grid">
<div class="card"><div class="lbl">CPU Utilization</div><div class="val" style="color:var(--pri)">${cpu_pct}%</div><div class="sub">${CPU_INFO_PHYSICAL_CORES}C / ${CPU_INFO_LOGICAL_CORES}T &bull; ${CPU_INFO_MHZ} MHz</div><div class="bar"><div class="fill" style="width:${cpu_pct}%;background:var(--pri)"></div></div></div>
<div class="card"><div class="lbl">Memory Utilization</div><div class="val" style="color:var(--acc)">${mem_pct}%</div><div class="sub">${ram_used} / ${ram_tot} (${ram_avail} avail)</div><div class="bar"><div class="fill" style="width:${mem_pct}%;background:var(--acc)"></div></div></div>
<div class="card"><div class="lbl">Storage Throughput</div><div class="val" style="color:var(--ok)">${disk_r}</div><div class="sub">Write: ${disk_w} &bull; ${#STORAGE_FS_MOUNT[@]} volumes</div></div>
<div class="card"><div class="lbl">Network Throughput</div><div class="val" style="color:#3b82f6">${net_rx}</div><div class="sub">Tx: ${net_tx} &bull; ${#NET_IFACES[@]} interfaces</div></div>
</div>
<div class="grid2">
<div class="panel"><div class="ph"><strong>System Identity</strong><span class="pill">${SYS_VIRT_TYPE}</span></div><div class="kv">
<div><div class="k">Hostname</div><div class="v">${SYS_HOSTNAME}</div></div><div><div class="k">Distribution</div><div class="v">${SYS_DISTRO_PRETTY}</div></div>
<div><div class="k">Kernel / Arch</div><div class="v">${SYS_KERNEL} (${SYS_ARCH})</div></div><div><div class="k">User / Uptime</div><div class="v">${SYS_CURRENT_USER} &bull; ${SYS_UPTIME_PRETTY}</div></div>
EOF

    if [[ "$SYS_IS_WSL" == "true" ]]; then
        cat << EOF >> "$target"
<div><div class="k">Host OS / Uptime</div><div class="v">Windows (${SYS_HOST_UPTIME})</div></div><div><div class="k">Host RAM / GPU</div><div class="v">${SYS_HOST_RAM_GB} &bull; ${SYS_HOST_GPU}</div></div>
EOF
    fi

    cat << EOF >> "$target"
</div></div>
<div class="panel"><div class="ph"><strong>CPU Metrics &amp; Per-Core Load</strong><span class="pill">${CPU_INFO_PHYSICAL_CORES}C / ${CPU_INFO_LOGICAL_CORES}T</span></div><div class="kv">
<div><div class="k">Model</div><div class="v">${CPU_INFO_MODEL}</div></div><div><div class="k">Clock</div><div class="v">${CPU_INFO_MHZ} MHz</div></div>
<div><div class="k">Load Averages</div><div class="v">${CPU_LOAD_1M}, ${CPU_LOAD_5M}, ${CPU_LOAD_15M}</div></div><div><div class="k">Tasks</div><div class="v">${CPU_LOAD_RUNNABLE} running / ${CPU_LOAD_TOTAL_PROCS} total</div></div>
</div><div class="cores">
EOF

    local i
    for i in "${!CPU_USAGE_CORES[@]}"; do
        echo "<div class=\"core\"><div class=\"k\">Core $i</div><div class=\"v\">${CPU_USAGE_CORES[$i]}%</div></div>" >> "$target"
    done

    cat << EOF >> "$target"
</div></div></div>
<div class="grid2">
<div class="panel"><div class="ph"><strong>Memory &amp; Swap</strong><span class="pill">${ram_used} / ${ram_tot}</span></div><div class="kv">
<div><div class="k">Total RAM</div><div class="v">${ram_tot}</div></div><div><div class="k">Used RAM</div><div class="v">${ram_used} (${mem_pct}%)</div></div>
<div><div class="k">Available / Free</div><div class="v">${ram_avail} / ${ram_free}</div></div><div><div class="k">Buffers / Cache</div><div class="v">${ram_cache}</div></div>
<div><div class="k">Swap</div><div class="v">${swap_used} / ${swap_tot} (${swap_pct}%)</div></div>
</div></div>
<div class="panel"><div class="ph"><strong>Thermals &amp; Power</strong><span class="pill">${BATTERY_STATUS}</span></div><div class="kv">
<div><div class="k">Thermal Status</div><div class="v">${THERMAL_STATUS}</div></div><div><div class="k">CPU Package Temp</div><div class="v">${THERMAL_CPU_TEMP}&deg;C</div></div>
<div><div class="k">Sensors / Fans</div><div class="v">${THERMAL_COUNT} sensors / ${THERMAL_FAN_COUNT} fans</div></div><div><div class="k">Battery</div><div class="v">${BATTERY_STATUS} (${BATTERY_PERCENT}%)</div></div>
</div></div></div>
<div class="panel"><div class="ph"><strong>Mounted Storage Volumes</strong><span class="pill">R: ${disk_r} | W: ${disk_w}</span></div>
<table><thead><tr><th>Device</th><th>Mountpoint</th><th>Capacity</th><th>Used</th><th>Usage</th></tr></thead><tbody>
EOF

    for i in "${!STORAGE_FS_MOUNT[@]}"; do
        printf "<tr><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s%%</td></tr>\n" \
            "${STORAGE_FS_DEVICE[$i]}" "${STORAGE_FS_MOUNT[$i]}" \
            "$(format_bytes $(( ${STORAGE_FS_SIZE_KB[$i]} * 1024 )))" \
            "$(format_bytes $(( ${STORAGE_FS_USED_KB[$i]} * 1024 )))" \
            "${STORAGE_FS_PERCENT[$i]}" >> "$target"
    done

    cat << EOF >> "$target"
</tbody></table></div>
<div class="panel"><div class="ph"><strong>Network Interfaces</strong><span class="pill">Rx: ${net_rx} | Tx: ${net_tx}</span></div>
<table><thead><tr><th>Interface</th><th>State</th><th>Rx Speed</th><th>Tx Speed</th><th>Total Rx / Tx</th></tr></thead><tbody>
EOF

    for i in "${!NET_IFACES[@]}"; do
        printf "<tr><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s / %s</td></tr>\n" \
            "${NET_IFACES[$i]}" "${NET_IFACE_STATUS[$i]}" \
            "$(format_speed "${NET_IFACE_RX_BPS[$i]}")" "$(format_speed "${NET_IFACE_TX_BPS[$i]}")" \
            "$(format_bytes "${NET_IFACE_TOTAL_RX[$i]}")" "$(format_bytes "${NET_IFACE_TOTAL_TX[$i]}")" >> "$target"
    done

    cat << EOF >> "$target"
</tbody></table></div>
<div class="panel"><div class="ph"><strong>Top Processes</strong><span class="pill">${#PROC_CPU_PID[@]} scanned</span></div>
<table><thead><tr><th>PID</th><th>User</th><th>% CPU</th><th>% MEM</th><th>Command</th></tr></thead><tbody>
EOF

    for i in "${!PROC_CPU_PID[@]}"; do
        [[ $i -ge 15 ]] && break
        printf "<tr><td>%s</td><td>%s</td><td>%s%%</td><td>%s%%</td><td>%s</td></tr>\n" \
            "${PROC_CPU_PID[$i]}" "${PROC_CPU_USER[$i]}" "${PROC_CPU_PCT[$i]}" "${PROC_CPU_MEM[$i]}" "${PROC_CPU_COMM[$i]}" >> "$target"
    done

    echo "</tbody></table></div><footer>SMD-TUI 2.0 &bull; Read-only non-root system report</footer></div></body></html>" >> "$target"

    if [[ -d "./exports" || -w "." ]]; then
        mkdir -p "./exports" 2>/dev/null || true
        [[ -d "./exports" && -w "./exports" && "$target" != "./exports/"* ]] && cp "$target" "./exports/$(basename "$target")" 2>/dev/null || true
    fi
    echo "$target"
}

export_report_txt() {
    local target
    target=$(_export_prepare "${1:-}" "$SMD_REPORT_DIR" "report" "txt")
    _export_collect_all 10

    cat << EOF > "$target"
================================================================================
SMD-TUI 2.0 System Intelligence Report | Generated: $(date +"%Y-%m-%d %H:%M:%S")
================================================================================
[SYSTEM] Host: $SYS_HOSTNAME | OS: $SYS_DISTRO_PRETTY | Kernel: $SYS_KERNEL ($SYS_ARCH)
         User: $SYS_CURRENT_USER | Env: $SYS_VIRT_TYPE | Uptime: $SYS_UPTIME_PRETTY
EOF
    if [[ "$SYS_IS_WSL" == "true" ]]; then
        echo "         Host OS: Windows | Up: $SYS_HOST_UPTIME | RAM: $SYS_HOST_RAM_GB | GPU: $SYS_HOST_GPU" >> "$target"
    fi
    cat << EOF >> "$target"

[CPU METRICS]
  Model: $CPU_INFO_MODEL (${CPU_INFO_PHYSICAL_CORES}C/${CPU_INFO_LOGICAL_CORES}T, ${CPU_INFO_MHZ} MHz)
  Usage: ${CPU_USAGE_TOTAL}% | Load: $CPU_LOAD_1M, $CPU_LOAD_5M, $CPU_LOAD_15M | Tasks: $CPU_LOAD_RUNNABLE/$CPU_LOAD_TOTAL_PROCS

[MEMORY & SWAP]
  RAM : $(format_bytes $(( MEM_USED_KB * 1024 ))) / $(format_bytes $(( MEM_TOTAL_KB * 1024 ))) (${MEM_USAGE_PERCENT}%) | Avail: $(format_bytes $(( MEM_AVAIL_KB * 1024 )))
  Swap: $(format_bytes $(( MEM_SWAP_USED_KB * 1024 ))) / $(format_bytes $(( MEM_SWAP_TOTAL_KB * 1024 ))) (${MEM_SWAP_PERCENT}%)

[STORAGE & DISK I/O]  Read: $(format_speed "$STORAGE_TOTAL_READ_BPS") | Write: $(format_speed "$STORAGE_TOTAL_WRITE_BPS")
EOF
    local i
    for i in "${!STORAGE_FS_MOUNT[@]}"; do
        printf "  %-18s %-12s %-12s %-6s %s\n" "${STORAGE_FS_DEVICE[$i]}" \
            "$(format_bytes $(( ${STORAGE_FS_SIZE_KB[$i]} * 1024 )))" \
            "$(format_bytes $(( ${STORAGE_FS_USED_KB[$i]} * 1024 )))" \
            "${STORAGE_FS_PERCENT[$i]}%" "${STORAGE_FS_MOUNT[$i]}" >> "$target"
    done
    printf "\n[NETWORK]  Total Rx: %s | Total Tx: %s\n" "$(format_speed "$NET_TOTAL_RX_BPS")" "$(format_speed "$NET_TOTAL_TX_BPS")" >> "$target"
    for i in "${!NET_IFACES[@]}"; do
        printf "  %-10s [%s] Rx: %s | Tx: %s\n" "${NET_IFACES[$i]}" "${NET_IFACE_STATUS[$i]}" \
            "$(format_speed "${NET_IFACE_RX_BPS[$i]}")" "$(format_speed "${NET_IFACE_TX_BPS[$i]}")" >> "$target"
    done
    printf "\n[THERMALS & POWER] Thermal: %s (%s°C) | Battery: %s (%s%%)\n\n[TOP 10 PROCESSES]\n" \
        "$THERMAL_STATUS" "$THERMAL_CPU_TEMP" "$BATTERY_STATUS" "$BATTERY_PERCENT" >> "$target"
    for i in "${!PROC_CPU_PID[@]}"; do
        [[ $i -ge 10 ]] && break
        printf "  %-7s %-12s %-7s %-7s %s\n" "${PROC_CPU_PID[$i]}" "${PROC_CPU_USER[$i]}" \
            "${PROC_CPU_PCT[$i]}%" "${PROC_CPU_MEM[$i]}%" "${PROC_CPU_COMM[$i]}" >> "$target"
    done
    echo "$target"
}

export_metrics_csv() {
    local target
    target=$(_export_prepare "${1:-}" "$SMD_EXPORT_DIR" "metrics" "csv")
    [[ -s "$target" ]] || echo "Timestamp,CPU_Usage,RAM_Used_MB,RAM_Total_MB,RAM_Usage_Pct,Disk_Read_Bps,Disk_Write_Bps,Net_Rx_Bps,Net_Tx_Bps,CPU_Temp_C" > "$target"
    echo "$(date +"%Y-%m-%d %H:%M:%S"),${CPU_USAGE_TOTAL},$(( MEM_USED_KB / 1024 )),$(( MEM_TOTAL_KB / 1024 )),${MEM_USAGE_PERCENT},${STORAGE_TOTAL_READ_BPS},${STORAGE_TOTAL_WRITE_BPS},${NET_TOTAL_RX_BPS},${NET_TOTAL_TX_BPS},${THERMAL_CPU_TEMP}" >> "$target"
    echo "$target"
}
