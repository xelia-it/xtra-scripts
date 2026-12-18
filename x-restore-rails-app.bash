#!/usr/bin/env bash

# ------------------------------------------------------------------------------
# Xtra Scripts
#
# Restore Rails app
#
# Restores a Rails app from the DB and storage archives created by
# x-backup-rails-app.
# ------------------------------------------------------------------------------

set -e

# Colors are initialized by a sourced helper library.
# shellcheck disable=SC2154

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd -P)"
source "$SOURCE_DIR/_colors.bash"
source "$SOURCE_DIR/_commons.bash"
source "$SOURCE_DIR/_settings.bash"

x_print_title "Restore Rails App"

# ------------------------------------------------------------------------------
# Settings

rails_folder=
db_username=
db_password=
db_name=
db_backup_filename=
storage_backup_filename=
restore_tmp_dir=

# ------------------------------------------------------------------------------
# Functions

function usage() {
    echo "Usage:"
    echo "    $(basename "$0") -b <backup filename> -s <storage filename>"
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
    echo

    printf '%s\n' "Database:"
    printf '%s\n' "  Username: ${color_white}${db_username}${color_reset}"
    echo

    printf '%s\n' "Backups:"
    printf '%s\n' "  DB:       ${color_white}${db_backup_filename}${color_reset}"
    printf '%s\n' "  Storage:  ${color_white}${storage_backup_filename}${color_reset}"
    echo
}

function check_params() {
    if [ "$rails_folder" == "" ]; then
        x_fail "Rails folder cannot be empty"
    fi
    if ! [ -d "$rails_folder" ]; then
        x_fail "Rails folder do not exists"
    fi
    if ! [ -f "$db_backup_filename" ]; then
        x_fail "DB backup filename do not exists"
    fi
    if ! [ -f "$storage_backup_filename" ]; then
        x_fail "Storage backup filename do not exists"
    fi
    if [ "$db_name" == "" ]; then
        x_fail "DB name cannot be empty"
    fi
    if [ "$db_username" == "" ]; then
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

function do_restore() {
    restore_tmp_dir=$(mktemp -d)
    trap 'rm -rf -- "$restore_tmp_dir"' EXIT

    local sql_file="$restore_tmp_dir/backup.sql"
    local archive_member
    if archive_member=$(tar -tf "$db_backup_filename" 2>/dev/null); then
        if [[ "$archive_member" == *$'\n'* || "$archive_member" == */* || "$archive_member" != *.sql ]]; then
            x_fail "DB backup archive must contain a single SQL file"
        fi
        tar -xOf "$db_backup_filename" -- "$archive_member" > "$sql_file"
    else
        local backup_file_type
        if ! backup_file_type=$(file -b -- "$db_backup_filename"); then
            x_fail "Failed to retrieve file type"
        fi
        case "$backup_file_type" in
            *gzip*)
                x_print_info "File $db_backup_filename is compressed with gzip"
                gzip -cd -- "$db_backup_filename" > "$sql_file"
                ;;
            *bzip2*)
                x_print_info "File $db_backup_filename is compressed with bz2"
                bzip2 -cd -- "$db_backup_filename" > "$sql_file"
                ;;
            *)
                x_print_info "Assume $db_backup_filename is a plain text"
                cp -- "$db_backup_filename" "$sql_file"
                ;;
        esac
    fi

    x_print_info "Restore DB backup ..."
    export PGPASSWORD="$db_password"
    if ! psql -U "$db_username" -h localhost "$db_name" < "$sql_file"; then
        x_fail "DB backup failed: aborting"
    fi

    x_print_info "Restore storage backup ..."
    mkdir -p "$rails_folder/storage"
    tar jxf "$storage_backup_filename" -C "$rails_folder"
}

# ------------------------------------------------------------------------------
# Main

function main() {
    x_handle_help_option "$@"
    while getopts ":b:s:r:d:u:p:h?" arg ; do
        case $arg in
            b)
                db_backup_filename=${OPTARG}
                ;;
            s)
                storage_backup_filename=${OPTARG}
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
    do_restore
}

main "$@"
