#!/usr/bin/env bash

# ------------------------------------------------------------------------------
# Xtra Scripts
#
# Git maintenance
#
# Shows statistics of a Git repo (-i) or runs cleanup and maintenance
# tasks such as gc, prune and fsck (-c).
# ------------------------------------------------------------------------------

set -e

# Colors and icons are initialized by sourced helper libraries.
# shellcheck disable=SC2154

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd -P)"
source "$SOURCE_DIR/_colors.bash"
source "$SOURCE_DIR/_commons.bash"
source "$SOURCE_DIR/_settings.bash"

x_print_title "Git Repo Maintenance"

# ------------------------------------------------------------------------------
# Settings

project_folder=$(pwd)
operation="info"
clean_untracked="n"

# ------------------------------------------------------------------------------
# Functions

function usage() {
    echo "Usage: $(basename "$0") [-i | -c] [-p <project>] [-h | -? | --help]"
    echo
    echo "Where:"
    echo "  -i              - show repository info and statistics (default)"
    echo "  -c              - cleanup and maintenance"
    echo "  -p <project>    - project root folder"
    echo "  -h | -? | --help - shows this help screen"
}

function check_git_repo() {
    if ! git rev-parse --git-dir > /dev/null 2>&1; then
        x_fail "Not a Git repo"
    fi
}

# Print current GIT directory
function print_current_dir() {
    x_print_info "Current directory: $(pwd)"
    echo
}

function show_repo_info() {
    pushd . &> /dev/null
    cd "$project_folder"
    check_git_repo

    x_print_subtitle "Statistics"

    print_current_dir

    x_print_info "Object count:"
    echo
    git count-objects -vH
    echo

    local remote_count
    remote_count=$(git branch -r | wc -l)
    x_print_info "Remote branches: ${remote_count}"
    echo

    local local_count
    local_count=$(git branch | wc -l)
    x_print_info "Local branches: ${local_count}"
    echo
    git branch --list
    echo

    x_print_info "Repository status:"
    echo
    if git status --short; then
        if [ -z "$(git status --short)" ]; then
            x_print_success "Working tree clean"
        fi
    fi
    echo

    local unpushed
    unpushed=$(git log --oneline '@{u}..' 2>/dev/null | wc -l)
    x_print_info "Commits to push: ${unpushed} commit(s)"
    echo

    popd &> /dev/null
}

function do_cleanup() {
    pushd . &> /dev/null
    cd "$project_folder"
    check_git_repo

    x_print_subtitle "Cleanup and maintenance"

    print_current_dir

    # Garbage collection with immediate pruning and max compression
    x_print_info "Garbage collection..."
    echo
    git gc --prune=now --aggressive
    echo

    # Removes invalid remote references
    x_print_info "Cleanup remote references..."
    echo
    if git remote get-url origin > /dev/null 2>&1; then
        git remote prune origin
    else
        x_print_info "No 'origin' remote: skipped"
    fi
    echo

    # Verify repository integrity
    x_print_info "Integrity check..."
    echo
    git fsck --full
    echo

    # Ask confirmation before removing untracked files
    x_print_info "Cleanup untracked files..."
    if [[ "$clean_untracked" == "y" ]]; then
        git clean -fd
    else
        x_print_info "Cleanup untracked files skipped"
    fi
    echo

    # Delete unreferenced objects
    x_print_info "Clean unreferenced objects..."
    git prune -v
    echo

    x_print_info "Final statistics:"
    echo
    git count-objects -vH
    echo

    x_print_success "Complete"

    popd &> /dev/null
}

# ------------------------------------------------------------------------------
# Main

function main() {
    x_handle_help_option "$@"
    while getopts ":h?icep:" arg ; do
        case $arg in
            i)
                operation="info"
                ;;
            c)
                operation="cleanup"
                ;;
            p)
                project_folder=${OPTARG}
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

    case "$operation" in
        info)
            show_repo_info
            ;;
        cleanup)
            do_cleanup
            ;;
    esac
}

main "$@"
