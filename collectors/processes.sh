#!/usr/bin/env bash
# collectors/processes.sh - Read-only top CPU and Memory processes collector

declare -a PROC_CPU_PID=() PROC_CPU_USER=() PROC_CPU_PCT=() PROC_CPU_MEM=() PROC_CPU_COMM=()
declare -a PROC_MEM_PID=() PROC_MEM_USER=() PROC_MEM_PCT=() PROC_MEM_MEM=() PROC_MEM_COMM=()
declare -a PROC_HOST_LINE=()

process_parse_file() {
    local file="$1" mode="${2:-cpu}" limit="${3:-25}"
    local m="CPU"
    [[ "$mode" != "cpu" ]] && m="MEM"

    local -n p_pid="PROC_${m}_PID" p_usr="PROC_${m}_USER" p_pct="PROC_${m}_PCT" p_mem="PROC_${m}_MEM" p_cmd="PROC_${m}_COMM"
    p_pid=(); p_usr=(); p_pct=(); p_mem=(); p_cmd=()
    [[ -r "$file" ]] || return 0

    local header=1 count=0 line
    while IFS= read -r line || [[ -n "$line" ]]; do
        if [[ $header -eq 1 ]]; then header=0; continue; fi
        [[ $count -ge $limit ]] && break

        local parts=($line)
        if [[ ${#parts[@]} -ge 5 ]]; then
            p_pid+=("${parts[0]}"); p_usr+=("${parts[1]}")
            p_pct+=("${parts[2]}"); p_mem+=("${parts[3]}")
            p_cmd+=("${parts[*]:4}")
            count=$((count + 1))
        fi
    done < "$file"
}

process_collect_host() {
    PROC_HOST_LINE=()
    [[ "${SYS_IS_WSL:-false}" == "true" ]] || return 0
    command -v powershell.exe >/dev/null 2>&1 || return 0

    local line
    while IFS= read -r line; do
        [[ -n "$line" ]] && PROC_HOST_LINE+=("$line")
    done < <(powershell.exe -NoProfile -NonInteractive -Command "
        Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 6 |
        ForEach-Object { '{0,-7} {1,-22} {2,7:N1} MB  {3,7:N1}s' -f \$_.Id, \$_.ProcessName, (\$_.WorkingSet64/1MB), ([double]\$_.CPU) }
    " 2>/dev/null | tr -d '\r' || true)
}

process_collect() {
    local limit="${1:-25}"
    process_parse_file <(ps -eo pid,user,%cpu,%mem,comm --sort=-%cpu 2>/dev/null || true) "cpu" "$limit"
    process_parse_file <(ps -eo pid,user,%cpu,%mem,comm --sort=-%mem 2>/dev/null || true) "mem" "$limit"
}
