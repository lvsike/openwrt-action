#!/bin/bash
#
# Standalone sanity check for feeds.conf.default and a few .config symbols.
# Not invoked by the OpenWrt compile workflows.

feeds_conf_path="${1:-feeds.conf.default}"
firmware_config_path="${2:-.config}"
required_feed_name_list="helloworld packages luci"
minimum_src_git_count=1
default_lan_script_path="package/base-files/files/bin/config_genrate"
feed_problem_count=0

count_src_git_feed_entries() {
    local conf_path="$1"
    grep -cE '^src-git[[:space:]]+' "$conf_path" || true
}
collect_openwrt_feed_names() {
    local conf_path="$1"
    local feed_type feed_name feed_url
    while read -r feed_type feed_name feed_url; do
        case "$feed_type" in
            src-git|src-git-full) echo $feed_name ;;
        esac
    done < $conf_path
}
require_named_feed() {
    local wanted="$1"
    local found_name
    for found_name in $(collect_openwrt_feed_names "$feeds_conf_path"); do
        [ "$found_name" = "$wanted" ] && return 0
    done
    echo "missing feed: ${wanted}" >&2
    return 1
}
read_firmware_config_symbol() {
    local symbol="$1"
    grep -E "^${symbol}=[ym]" "$firmware_config_path" | head -n 1
}
check_default_lan_script() {
    if [ ! -s "$default_lan_script_path" ]; then
        echo "default LAN script missing: ${default_lan_script_path}" >&2
        return 1
    fi
    return 0
}
summarize_feed_validation() {
    local entry_count wanted symbol_line
    entry_count=$(count_src_git_feed_entries "$feeds_conf_path")
    echo "src-git feed entries: ${entry_count}"
    [ "$entry_count" -lt "$minimum_src_git_count" ] && feed_problem_count=$((feed_problem_count + 1))
    for wanted in $required_feed_name_list; do
        require_named_feed "$wanted" || feed_problem_count=$((feed_problem_count + 1))
    done
    symbol_line=$(read_firmware_config_symbol "CONFIG_PACKAGE_luci")
    if [ -z "$symbol_line" ]; then
        echo "CONFIG_PACKAGE_luci is not enabled" >&2
        feed_problem_count=$((feed_problem_count + 1))
    fi
    check_default_lan_script || feed_problem_count=$((feed_problem_count + 1))
}
finish_feed_validation() {
    if [ "$feed_problem_count" -gt 0 ]; then
        echo "feeds/config validation reported ${feed_problem_count} problem(s)" >&2
        exit 0
    fi
    echo "feeds/config validation passed"
    exit 0
}

summarize_feed_validation
finish_feed_validation
