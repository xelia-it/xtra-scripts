#!/usr/bin/env bash

# ------------------------------------------------------------------------------
# Xtra Scripts
#
# Extract MIME attachments
#
# Extracts the base64 MIME attachments found in a log or email file
# and saves them as files.
# ------------------------------------------------------------------------------

set -e

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd -P)"
source "$SOURCE_DIR/_colors.bash"
source "$SOURCE_DIR/_commons.bash"

x_print_title "Extract MIME attachments"

# ------------------------------------------------------------------------------
# Settings

input_file=
outdir="extracted_attachments"

# ------------------------------------------------------------------------------
# Functions

function usage() {
    echo "Usage: $(basename "$0") <input file> [-h | -? | --help]"
    echo
    echo "Where:"
    echo "  <input file>  - log/email file containing base64 MIME attachments"
    echo "  -h | -? | --help - shows this help screen"
}

function check_params() {
    if [ "$input_file" == "" ]; then
        x_fail "Input file cannot be empty"
    fi
    if ! [ -f "$input_file" ]; then
        x_fail "Input file do not exists"
    fi
}

function extract_attachments() {
    mkdir -p "$outdir"

    local part_counter=0
    declare -A name_count

    local in_base64=0
    local filename=""
    local mimetype=""
    local base64file=""
    local line
    local rawname
    local ext
    local base
    local count
    local name

    while IFS= read -r line || [ -n "$line" ]; do
        # Extract filename
        if echo "$line" | grep -i "filename=" >/dev/null; then
            rawname=$(echo "$line" | sed -n 's/.*filename=["]*\([^";]*\).*/\1/p')
            filename="$rawname"
            continue
        fi

        # Extract MIME type
        if echo "$line" | grep -i "^Content-Type:" >/dev/null; then
            mimetype=$(echo "$line" | sed -n 's/Content-Type:[ \t]*\([^;]*\).*/\1/p')
            continue
        fi

        # Start base64 content
        if echo "$line" | grep -i "Content-Transfer-Encoding: base64" >/dev/null; then
            in_base64=1
            part_counter=$((part_counter + 1))

            # Use an automatic filename if none is present
            if [ -z "$filename" ]; then
                ext=$(echo "$mimetype" | tr '/' '-')
                filename="part-$(printf "%04d" $part_counter).$ext"
            fi

            # If the name already exists, append (1), (2), ...
            base="$filename"
            count="${name_count[$filename]}"
            if [ -n "$count" ]; then
                count=$((count + 1))
                name_count[$filename]=$count
                ext="${filename##*.}"
                name="${filename%.*}"
                filename="${name}($count).$ext"
            else
                name_count[$filename]=0
            fi

            base64file="$outdir/$filename.base64"
            echo -n "" > "$base64file"
            continue
        fi

        # Skip blank line
        if [ "$in_base64" -eq 1 ] && [ -z "$line" ]; then
            continue
        fi

        # Collect base64 lines
        if [ "$in_base64" -eq 1 ]; then
            if echo "$line" | grep -Eq '^[A-Za-z0-9+/=]+$'; then
                echo "$line" >> "$base64file"
            else
                x_print_success "Saved: $base64file"
                in_base64=0
                filename=""
                base64file=""
                mimetype=""
            fi
        fi
    done < "$input_file"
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

    input_file="$1"

    check_params
    extract_attachments
}

main "$@"
