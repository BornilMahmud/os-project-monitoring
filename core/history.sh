#!/usr/bin/env bash
# core/history.sh - Bounded in-memory ring buffers for live monitoring graphs

HIST_RETENTION=60
declare -a HIST_CPU=() HIST_MEM=() HIST_TEMP=() HIST_NET_RX=() HIST_NET_TX=() HIST_DISK_R=() HIST_DISK_W=()

history_init() {
    HIST_RETENTION="${1:-60}"
    HIST_CPU=(); HIST_MEM=(); HIST_TEMP=(); HIST_NET_RX=(); HIST_NET_TX=(); HIST_DISK_R=(); HIST_DISK_W=()
}

_history_ref() {
    case "$1" in
        cpu|mem|temp|net_rx|net_tx|disk_r|disk_w) return 0 ;;
        *) return 1 ;;
    esac
}

history_push() {
    local metric="$1" val="${2:-0}"
    _history_ref "$metric" || return 0
    local -n buf="HIST_${metric^^}"
    buf+=("$val")
    if [[ ${#buf[@]} -gt $HIST_RETENTION ]]; then
        buf=("${buf[@]:1}")
    fi
}

history_get_series() {
    local metric="$1"
    _history_ref "$metric" || return 0
    local -n buf="HIST_${metric^^}"
    echo "${buf[*]:-}"
}

_history_stat() {
    local mode="$1" metric="$2"
    local series=($(history_get_series "$metric"))
    if [[ ${#series[@]} -eq 0 ]]; then echo 0; return 0; fi

    local acc="${series[0]}" sum=0 v
    for v in "${series[@]}"; do
        sum=$(( sum + v ))
        if [[ "$mode" == "min" && $v -lt $acc ]]; then acc="$v"; fi
        if [[ "$mode" == "max" && $v -gt $acc ]]; then acc="$v"; fi
    done
    if [[ "$mode" == "avg" ]]; then echo $(( sum / ${#series[@]} )); else echo "$acc"; fi
}

history_get_min() { _history_stat "min" "$1"; }
history_get_max() { _history_stat "max" "$1"; }
history_get_avg() { _history_stat "avg" "$1"; }
