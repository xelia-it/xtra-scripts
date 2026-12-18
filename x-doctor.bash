#!/usr/bin/env bash

# ------------------------------------------------------------------------------
# Xtra Scripts
#
# Doctor
#
# Shows package version, user folders, projects root and which required
# external tools are installed or missing.
# ------------------------------------------------------------------------------

set -e

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd -P)"
source "$SOURCE_DIR/_colors.bash"
source "$SOURCE_DIR/_commons.bash"
source "$SOURCE_DIR/_settings.bash"

x_print_title "Doctor"

# ------------------------------------------------------------------------------
# Settings

# External tools required by every script
commands=(git which sed grep sort uniq)

# Extra tools required by specific scripts only ("tool:script" pairs)
optional_commands=(
    "pg_dump:x-backup-rails-app.bash"
    "psql:x-restore-rails-app.bash"
    "tar:x-backup-rails-app.bash, x-restore-rails-app.bash"
    "gzip:x-restore-rails-app.bash"
    "bzip2:x-restore-rails-app.bash"
    "file:x-restore-rails-app.bash, x-log-extract-mime.bash"
    "apt-get:x-build-emacs-from-scratch.bash, x-system-clean.bash"
    "dpkg:x-build-emacs-from-scratch.bash"
    "journalctl:x-system-clean.bash"
    "docker:x-system-clean.bash"
    "npm:x-system-clean.bash"
    "flatpak:x-system-clean.bash"
)

# ------------------------------------------------------------------------------
# Functions

function usage() {
    echo "Usage: $(basename "$0") [-h | -? | --help]"
    echo
    echo "Where:"
    echo "  -h | -? | --help  - shows this help screen"
}

function show_package_info() {
    local xelia_scripts_folder=$(x_script_folder)
    local xelia_scripts_version
    if ! xelia_scripts_version=$(git --git-dir="${xelia_scripts_folder}/.git" describe --first-parent --abbrev=0 2>/dev/null); then
        xelia_scripts_version=$(git --git-dir="${xelia_scripts_folder}/.git" rev-parse --short HEAD)
    fi
    x_print_subtitle "Package:"
    printf '%s\n' "   Name:          ${color_white}${x_xtra_scripts_name}${color_reset}"
    printf '%s\n' "   Version:       ${color_white}${xelia_scripts_version}${color_reset}"
    printf '%s\n' "   Installed in:  ${color_white}${xelia_scripts_folder}${color_reset}"
    echo
}

function show_user_folders() {
    x_print_subtitle "User folders:"
    printf '%s\n' "   Config:        ${color_white}${x_conf_folder_config}${color_reset}"
    printf '%s\n' "   Cache:         ${color_white}${x_conf_folder_cache}${color_reset}"
    printf '%s\n' "   Data:          ${color_white}${x_conf_folder_data}${color_reset}"
    printf '%s\n' "   State:         ${color_white}${x_conf_folder_state}${color_reset}"
    echo
}

function show_projects_info() {
    local projects_folder=$(x_read_config "projects_folder" "$HOME/Projects/")
    x_print_subtitle "Projects:"
    printf '%s\n' "   Root folder:   ${color_white}${projects_folder}${color_reset}"
    echo
}

# print_tool_status($tool, [$extra])
#
# Print FOUND/MISSING status for $tool, with an optional trailing note.
#
function print_tool_status() {
    local tool="$1" extra="${2:-}" color icon status
    if command -v "$tool" > /dev/null 2>&1; then
        color=$color_green
        icon=$icon_check_mark
        status="FOUND"
    else
        color=$color_yellow
        icon="!"
        status="MISSING"
    fi
    printf '%s  %-15s%-10s%s\n' "${color}${icon}${color_reset}" "$tool" "$status" "$extra"
}

function show_external_tools() {
    x_print_subtitle "External tools:"
    local idx
    for idx in "${!commands[@]}"; do
        print_tool_status "${commands[idx]}"
    done
    echo
}

function show_optional_tools() {
    x_print_subtitle "Extra tools (only needed by specific scripts):"
    local entry tool script
    for entry in "${optional_commands[@]}"; do
        tool="${entry%%:*}"
        script="${entry#*:}"
        print_tool_status "$tool" "(${script})"
    done
}

# ------------------------------------------------------------------------------
# Main

function main() {
    x_handle_help_option "$@"
    while getopts ":h?" arg ; do
        case $arg in
            h)
                usage
                exit 0
                ;;
            : | \?)
                x_handle_getopts_error "$arg"
                ;;
            *)
                usage
                exit 1
                ;;
        esac
    done
    shift $((OPTIND-1))

    show_package_info
    show_user_folders
    show_projects_info
    show_external_tools
    show_optional_tools
}

main "$@"
