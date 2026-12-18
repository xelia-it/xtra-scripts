#!/usr/bin/env bash

# ------------------------------------------------------------------------------
# Xtra Scripts
#
# Backup Rails app
#
# Dumps the PostgreSQL database and archives the storage folder of a Rails app
# into compressed (tar.bz2) files in the backup folder.
# ------------------------------------------------------------------------------

set -e

# Colors are initialized by a sourced helper library.
# shellcheck disable=SC2154

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd -P)"
source "$SOURCE_DIR/_colors.bash"
source "$SOURCE_DIR/_commons.bash"
source "$SOURCE_DIR/_settings.bash"

x_print_title "Backup Rails App"

# ------------------------------------------------------------------------------
# Settings

rails_folder=
db_username=
db_password=
db_name=
backup_folder="$HOME/backup"
hostname="$(hostname)"
timestamp="$(date --utc +%Y%m%d%H%M%S)"
db_filename="${timestamp}-${hostname}-backup-db"
storage_filename="${timestamp}-${hostname}-backup-storage"

# ------------------------------------------------------------------------------
# Functions

function usage() {
    echo "Usage:"
    echo "    $(basename "$0") [-b <backup folder>]"
    echo "    -r <rails folder>"
    echo "    -d <db name> -u <db username> [-p <db password>]"
    echo "    [-h | -? | --help]"
    echo
    echo "If -p is omitted, the PGPASSWORD env var is used if set, otherwise the"
    echo "password is asked interactively."
}

# shellcheck disable=SC2154
function print_settings() {
    printf '%s\n' "Folders:"
    printf '%s\n' "  Rails:    ${color_white}${rails_folder}${color_reset}"
    printf '%s\n' "  Backup:   ${color_white}${backup_folder}${color_reset}"
    echo

    printf '%s\n' "Database:"
    printf '%s\n' "  Username: ${color_white}${db_username}${color_reset}"
    echo

    printf '%s\n' "Backups:"
    printf '%s\n' "  DB:       ${color_white}${db_filename}.tar.bz2${color_reset}"
    printf '%s\n' "  Storage:  ${color_white}${storage_filename}.tar.bz2${color_reset}"
    echo
}

function check_params() {
    if [ -z "$rails_folder" ]; then
        x_fail "Rails folder cannot be empty"
    fi
    if [ ! -d "$rails_folder" ]; then
        x_fail "Rails folder does not exist"
    fi
    if [ ! -d "$rails_folder/storage" ]; then
        x_fail "Rails storage folder does not exist"
    fi
    mkdir -p -- "$backup_folder"
    if [ ! -d "$backup_folder" ]; then
        x_fail "Backup folder cannot be created"
    fi
    if [ -z "$db_name" ]; then
        x_fail "DB name cannot be empty"
    fi
    if [ -z "$db_username" ]; then
        x_fail "DB username cannot be empty"
    fi
}

function ask_db_password() {
    if [ -n "$db_password" ]; then
        return
    fi
    if [ -n "${PGPASSWORD:-}" ]; then
        db_password="$PGPASSWORD"
        return
    fi
    [ -t 0 ] || x_fail "DB password required (-p, or the PGPASSWORD env var) when not running interactively"
    read -r -s -p "DB password: " db_password >&2
    echo >&2
    [ -n "$db_password" ] || x_fail "DB password cannot be empty"
}

function do_backup() {
    local tmp_dir
    tmp_dir=$(mktemp -d)
    trap 'rm -rf -- "$tmp_dir"' EXIT

    local db_dump_path="$tmp_dir/${db_filename}.sql"
    local db_archive_path="$backup_folder/${db_filename}.tar.bz2"
    local storage_archive_path="$backup_folder/${storage_filename}.tar.bz2"

    x_print_info "Creating DB backup ..."
    export PGPASSWORD="$db_password"
    if ! pg_dump -U "$db_username" -h localhost -d "$db_name" > "$db_dump_path"; then
        echo
        x_fail "DB backup failed: aborting"
    fi
    tar -cjf "$db_archive_path" -C "$tmp_dir" "$(basename "$db_dump_path")"
    rm -f -- "$db_dump_path"

    x_print_info "Creating storage backup ..."
    tar -cjf "$storage_archive_path" -C "$rails_folder" storage
}

# ------------------------------------------------------------------------------
# Main

function main() {
    x_handle_help_option "$@"
    while getopts ":b:r:d:u:p:h?" arg ; do
        case $arg in
            b)
                backup_folder=${OPTARG}
                ;;
            r)
                rails_folder=${OPTARG}
                ;;
            d)
                db_name=${OPTARG}
                ;;
            u)
                db_username=${OPTARG}
                ;;
            p)
                db_password=${OPTARG}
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

    print_settings
    check_params
    ask_db_password
    do_backup
}

main "$@"
