#!/usr/bin/env bash
# collectors/storage.sh - Read-only storage & disk I/O collector (/proc/diskstats, df)

STORAGE_TOTAL_READ_BPS=0; STORAGE_TOTAL_WRITE_BPS=0
declare -a STORAGE_FS_DEVICE=() STORAGE_FS_MOUNT=() STORAGE_FS_SIZE_KB=()
declare -a STORAGE_FS_USED_KB=() STORAGE_FS_AVAIL_KB=() STORAGE_FS_PERCENT=()
_PREV_DISK_READ_SECTORS=0; _PREV_DISK_WRITE_SECTORS=0; _PREV_DISK_TIME=0

storage_collect_io() {
    local diskstats_file="${1:-/proc/diskstats}" cur_time="${2:-$(date +%s)}"
    if [[ ! -f "$diskstats_file" || ! -r "$diskstats_file" ]]; then
        STORAGE_TOTAL_READ_BPS=0; STORAGE_TOTAL_WRITE_BPS=0; return 0
    fi

    local total_r=0 total_w=0 line
    while IFS= read -r line || [[ -n "$line" ]]; do
        local parts=($line)
        if [[ ${#parts[@]} -ge 10 ]] && [[ "${parts[2]}" =~ ^(sd[a-z]|nvme[0-9]+n[0-9]+|vd[a-z]|hd[a-z]|mmcblk[0-9]+)$ ]]; then
            total_r=$(( total_r + parts[5] ))
            total_w=$(( total_w + parts[9] ))
        fi
    done < "$diskstats_file"

    if [[ $_PREV_DISK_TIME -gt 0 ]]; then
        local elapsed=$(( cur_time - _PREV_DISK_TIME ))
        if [[ $elapsed -gt 0 ]]; then
            local dr=$(( total_r - _PREV_DISK_READ_SECTORS )) dw=$(( total_w - _PREV_DISK_WRITE_SECTORS ))
            [[ $dr -lt 0 ]] && dr=0; [[ $dw -lt 0 ]] && dw=0
            STORAGE_TOTAL_READ_BPS=$(calc_rate "$(( dr * 512 ))" "$elapsed")
            STORAGE_TOTAL_WRITE_BPS=$(calc_rate "$(( dw * 512 ))" "$elapsed")
        fi
    fi
    _PREV_DISK_READ_SECTORS="$total_r"; _PREV_DISK_WRITE_SECTORS="$total_w"; _PREV_DISK_TIME="$cur_time"
}

storage_collect_filesystems() {
    STORAGE_FS_DEVICE=(); STORAGE_FS_MOUNT=(); STORAGE_FS_SIZE_KB=()
    STORAGE_FS_USED_KB=(); STORAGE_FS_AVAIL_KB=(); STORAGE_FS_PERCENT=()

    local -a df_cmd=(df -P -k)
    df -x tmpfs >/dev/null 2>&1 && df_cmd=(df -P -k -x tmpfs -x devtmpfs -x squashfs)

    local header=1 line
    while IFS= read -r line || [[ -n "$line" ]]; do
        if [[ $header -eq 1 ]]; then header=0; continue; fi
        local parts=($line)
        if [[ ${#parts[@]} -ge 6 ]]; then
            local mount="${parts[*]:5}"
            # Ignore virtual, kernel-header (/usr/src), and snap read-only mounts
            if [[ "$mount" =~ ^/(dev|sys|proc|usr/lib|usr/src|mnt/wsl|run|snap) || "$mount" == "/init" ]]; then
                continue
            fi
            STORAGE_FS_DEVICE+=("${parts[0]}")
            STORAGE_FS_SIZE_KB+=("${parts[1]}")
            STORAGE_FS_USED_KB+=("${parts[2]}")
            STORAGE_FS_AVAIL_KB+=("${parts[3]}")
            STORAGE_FS_PERCENT+=("${parts[4]%\%}")
            STORAGE_FS_MOUNT+=("$mount")
        fi
    done < <("${df_cmd[@]}" 2>/dev/null || df -P -k 2>/dev/null || true)
}

storage_collect() {
    storage_collect_io "/proc/diskstats" "$(date +%s)"
    storage_collect_filesystems
}
