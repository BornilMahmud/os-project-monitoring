#!/usr/bin/env bash
# ui/navigation.sh - Tab routing, scrolling, and view state

UI_CURRENT_TAB=1; UI_TAB_NAME="Overview"; NAV_SCROLL_OFFSET=0; UI_PAUSED="false"; UI_SHOW_HELP="false"
UI_TAB_NAMES=("Overview" "CPU" "Memory" "Processes" "Thermals" "Storage" "Network" "Battery" "Alerts" "Settings")

nav_init() {
    UI_CURRENT_TAB=1; UI_TAB_NAME="${UI_TAB_NAMES[0]}"; NAV_SCROLL_OFFSET=0
    UI_PAUSED="false"; UI_SHOW_HELP="false"
}

nav_set_tab() {
    local target="$1"
    if [[ "$target" =~ ^[0-9]+$ ]] && [[ $target -ge 1 && $target -le 10 ]]; then
        UI_CURRENT_TAB="$target"; UI_TAB_NAME="${UI_TAB_NAMES[$((target - 1))]}"; NAV_SCROLL_OFFSET=0
    fi
}

nav_next_tab() { nav_set_tab "$(( UI_CURRENT_TAB >= 10 ? 1 : UI_CURRENT_TAB + 1 ))"; }
nav_prev_tab() { nav_set_tab "$(( UI_CURRENT_TAB <= 1 ? 10 : UI_CURRENT_TAB - 1 ))"; }

nav_scroll_down() {
    local max_items="${1:-100}"
    [[ $(( NAV_SCROLL_OFFSET + 1 )) -lt $max_items ]] && NAV_SCROLL_OFFSET=$(( NAV_SCROLL_OFFSET + 1 )) || true
}

nav_scroll_up() { [[ $NAV_SCROLL_OFFSET -gt 0 ]] && NAV_SCROLL_OFFSET=$(( NAV_SCROLL_OFFSET - 1 )) || true; }
nav_scroll_reset() { NAV_SCROLL_OFFSET=0; }
nav_toggle_pause() { UI_PAUSED=$([[ "$UI_PAUSED" == "true" ]] && echo "false" || echo "true"); }
nav_toggle_help() { UI_SHOW_HELP=$([[ "$UI_SHOW_HELP" == "true" ]] && echo "false" || echo "true"); }
