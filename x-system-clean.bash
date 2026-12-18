#!/usr/bin/env bash

# ------------------------------------------------------------------------------
# Xtra Scripts
#
# System cleanup
#
# Frees disk space by cleaning apt, journal logs, thumbnails, Docker,
# pip and npm caches. Asks for confirmation unless -f is given.
# ------------------------------------------------------------------------------

set -e

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd -P)"
source "$SOURCE_DIR/_colors.bash"
source "$SOURCE_DIR/_commons.bash"
source "$SOURCE_DIR/_settings.bash"

x_print_title "System cleanup"

# ------------------------------------------------------------------------------
# Settings

force=false

# ------------------------------------------------------------------------------
# Functions

# print_section($message)
#
# Print a section subtitle with proper colors and extra line separator
#
function print_section() {
    x_print_info "$1"
    echo
}

function usage() {
    echo "Usage: $(basename "$0") [-f] [-h | -? | --help]"
    echo
    echo "Where:"
    echo "  -f           - skip confirmation prompt"
    echo "  -h | -? | --help  - shows this help screen"
}

function confirm_cleanup() {
    if [ "$force" = true ]; then
        return 0
    fi

    echo
    if ! x_confirm "This will clear package caches, Docker data, npm/pip cache, and logs. Continue?"; then
        x_print_warning "Cleanup cancelled."
        exit 0
    fi
}

function do_cleanup() {
    confirm_cleanup
    x_ensure_user_is_root

    local target_user target_home
    target_user="${SUDO_USER:-root}"
    target_home=$(getent passwd "$target_user" | cut -d: -f6)
    [ -n "$target_home" ] || x_fail "Could not resolve the home folder of user $target_user"

    print_section "Clean apt cache..."

    sudo apt-get autoremove -y
    sudo apt-get autoclean -y
    sudo apt-get clean -y
    echo

    print_section "Remove cache and lock file cache no more used..."

    sudo rm -rf /var/lib/apt/lists/*
    sudo rm -rf /var/cache/apt/archives/*
    sudo rm -rf /var/cache/*

    print_section "Cleanup old logs..."

    sudo journalctl --vacuum-time=7d
    sudo journalctl --rotate
    sudo journalctl --vacuum-size=100M
    echo

    print_section "Cleanup thumbnails (user: $target_user)..."

    rm -rf -- "$target_home/.cache/thumbnails/"*

    print_section "Cleanup Docker (if present)..."

    if command -v docker >/dev/null 2>&1; then
        docker system prune -af
        echo
    fi

    print_section "Cleanup pip cache (user: $target_user)..."

    rm -rf -- "$target_home/.cache/pip"

    print_section "Cleanup npm cache (user: $target_user, if present)..."

    if command -v npm >/dev/null 2>&1; then
        sudo -u "$target_user" npm cache clean --force
    fi

    print_section "Cleanup with flatpak (if present)..."

    if command -v flatpak >/dev/null 2>&1; then
        flatpak uninstall --unused -y
    fi

    x_print_success "Complete"
}

# ------------------------------------------------------------------------------
# Main

function main() {
    x_handle_help_option "$@"
    while getopts ":h?f" arg ; do
        case $arg in
            f)
                force=true
                ;;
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

    do_cleanup
}

main "$@"
