#!/usr/bin/env bash
# ui/graphs.sh - Live Unicode block and ASCII terminal graph renderers

render_gauge_bar() {
    local percent="${1:-0}" width="${2:-20}" style="${3:-blocks}"
    percent=$(clamp "$percent" 0 100)
    local filled=$(( (percent * width) / 100 ))
    local empty=$(( width - filled ))
    local f_ch="█" e_ch="░" f_str="" e_str="" i
    [[ "$style" == "ascii" ]] && { f_ch="="; e_ch="-"; }

    for ((i=0; i<filled; i++)); do f_str="${f_str}${f_ch}"; done
    for ((i=0; i<empty; i++)); do e_str="${e_str}${e_ch}"; done
    echo "[${f_str}${e_str}] ${percent}%"
}

render_sparkline() {
    local style="${1:-blocks}"
    shift
    local values=("$@")
    [[ ${#values[@]} -eq 0 ]] && { echo ""; return 0; }

    local spark="" v idx
    local block_glyphs=(" " "▂" "▃" "▄" "▅" "▆" "▇" "█")
    local ascii_glyphs=("_" "." "-" "*" "#")

    for v in "${values[@]}"; do
        v=$(clamp "$v" 0 100)
        if [[ "$style" == "ascii" ]]; then
            idx=$(( v * 4 / 100 )); [[ $idx -ge 5 ]] && idx=4
            spark="${spark}${ascii_glyphs[$idx]}"
        else
            idx=$(( v * 7 / 100 )); [[ $idx -ge 8 ]] && idx=7
            spark="${spark}${block_glyphs[$idx]}"
        fi
    done
    echo "$spark"
}

render_trend_chart() {
    local height="${1:-6}" width="${2:-50}" max_val="${3:-100}" label="${4:-History}"
    shift 4
    local values=("$@")
    [[ $max_val -le 0 ]] && max_val=100
    [[ ${#values[@]} -gt $width ]] && values=("${values[@]:$(( ${#values[@]} - width ))}")

    echo "  ┌─ ${label} (Max: ${max_val}) ───────────────────────────────────┐"
    local row col
    for ((row=height; row>=1; row--)); do
        local row_t=$(( (row * max_val) / height )) prev_t=$(( ((row - 1) * max_val) / height )) line_str=""
        for ((col=0; col<width; col++)); do
            local val="${values[$col]:-0}"
            if [[ $val -ge $row_t ]]; then line_str="${line_str}█"
            elif [[ $val -gt $prev_t ]]; then line_str="${line_str}▄"
            else line_str="${line_str} "
            fi
        done
        printf "  │%3d%% │%s│\n" "$row_t" "$line_str"
    done
    local bot=""
    for ((col=0; col<width; col++)); do bot="${bot}─"; done
    echo "  └───┴─${bot}┘"
}
