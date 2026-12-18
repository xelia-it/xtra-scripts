# ------------------------------------------------------------------------------
# Xtra Scripts
#
# Shared helpers
# ------------------------------------------------------------------------------

# Colors and icons are initialized by sourced helper libraries.
# shellcheck disable=SC2154

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd -P)"
source "$SOURCE_DIR/_colors.bash"
source "$SOURCE_DIR/_icons.bash"

# x_print_title($message)
#
# Print main script title.
# If $message is empty nothing will be printed.
#
function x_print_title() {
    if [ -n "$1" ]; then
        printf '%s\n' "${color_white}${color_on_red}${icon_heavy_right_pointing_angle}${icon_heavy_left_pointing_angle}${color_reset} ${color_red}$1${color_reset}"
        echo
    fi
}

# x_print_subtitle($message)
#
# Print subtitle.
# If $message is empty nothing will be printed.
#
function x_print_subtitle() {
    if [ -n "$1" ]; then
        printf '%s\n' "${color_bright_white}   $1${color_reset}"
        echo
    fi
}

# x_print_error($message)
#
# Print an error message.
# If $message is empty nothing will be printed.
#
function x_print_error() {
    if [ -n "$1" ]; then
        printf '%b  %s\n\n' "${color_bright_red}${icon_cross_mark}${color_reset}" "$1"
    fi
}

# x_print_warning($message)
#
# Print a warning message.
#
function x_print_warning() {
    if [ -n "$1" ]; then
        printf '%b  %s\n' "${color_yellow}!${color_reset}" "$1"
    fi
}


# x_print_info($message)
#
# Print an informational message.
#
function x_print_info() {
    if [ -n "$1" ]; then
        printf '%b  %s\n' "${color_bright_cyan}${icon_chevron_right}${color_reset}" "$1"
    fi
}

# x_print_success($message)
#
# Print a success message.
#
function x_print_success() {
    if [ -n "$1" ]; then
        printf '%b  %s\n' "${color_green}${icon_check_mark}${color_reset}" "$1"
    fi
}

# x_print_error($message)
#
# Print an error message and exit immediately.
# Also it immediately exit the script with an error code.
#
# The error code is $2 parameter.
# If not provided it defaults to 1.
#
function x_fail {
    x_print_error "$1"
    exit "${2-1}"
}

# x_confirm($message)
#
# Ask a yes/no question (default no).
# Returns 0 on yes, 1 otherwise. Fails if there is no terminal to ask on.
#
function x_confirm() {
    if [ ! -t 0 ]; then
        x_fail "Confirmation required but no terminal available"
    fi
    local answer
    read -r -p "$(printf '%b' "${color_yellow}?${color_reset}")  $1 [y/N] " answer
    [[ "$answer" =~ ^[yY]([eE][sS])?$ ]]
}

# Handle help before getopts parses the short options.
function x_handle_help_option() {
    local arg
    for arg in "$@"; do
        [ "$arg" = "--" ] && break
        case "$arg" in
            -h | -\? | --help)
                usage
                exit 0
                ;;
        esac
    done
}

# Report getopts errors; an explicitly declared '?' option requests help.
function x_handle_getopts_error() {
    case "$1" in
        :)
            x_fail "Option -${OPTARG} requires an argument"
            ;;
        \?)
            if [ "${OPTARG:-}" = "?" ]; then
                usage
                exit 0
            fi
            x_fail "Invalid option: -${OPTARG}"
            ;;
    esac
}

# x_script_folder()
#
# Returns the current script folder.
#
function x_script_folder() {
    local folder
    folder=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)
    echo "$folder"
}

# x_script_filename()
#
# Returns the base name of the script.
#
function x_script_filename() {
    local filename
    filename=$(basename -- "$0")
    echo "$filename"
}

# x_string_remove_pattern($original, $pattern)
#
# Removes $pattern occurences from $original string.
#
function x_string_remove_pattern() {
    echo "${1//$2}"
}

# x_ensure_user_is_root
#
# Exit with error code 1 if the user is not root (or sudo).
#
function x_ensure_user_is_root() {
    if [ "$EUID" -ne 0 ]; then
        x_fail "Please run as root."
    fi
}
