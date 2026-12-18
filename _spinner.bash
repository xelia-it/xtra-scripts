# ------------------------------------------------------------------------------
# Xtra Scripts
#
# Spinner
# ------------------------------------------------------------------------------

# Colors and icons are initialized by sourced helper libraries.
# shellcheck disable=SC2154

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd -P)"
if ! declare -F x_fail >/dev/null; then
    source "$SOURCE_DIR/_commons.bash"
fi

# start_spinner($message)
#
# Start a spinner.
# If $message is specified then it will be printed after the spinner.
function x_start_spinner {
    # $1 : msg to display
    __spinner "start" "${1}" &
    # set global spinner pid
    __sp_pid=$!
    disown
}

# stop_spinner($message)
#
# Stop the last spinner.
# The current message is ignored.
function x_stop_spinner {
    # $1 : command exit status
    if [[ ! "${1:-}" =~ ^[0-9]+$ ]]; then
        x_fail "Spinner exit status must be numeric"
    fi
    if [[ -z "${__sp_pid:-}" ]]; then
        x_fail "Spinner is not running"
    fi
    __spinner "stop" "$1" "$__sp_pid"
    unset __sp_pid
}

# Private

function __spinner() {
    # $1 start/stop
    #
    # on start: $2 display message
    # on stop : $2 process exit status
    #           $3 spinner function pid (supplied from stop_spinner)

    local on_success=$icon_check_mark
    local on_fail=$icon_cross_mark

    # Declarative array of all icons.
    # Please note that the array starts from 1.
    num_icons=11
    declare -A icons
    icons[1]=${icon_dots_1}
    icons[2]=${icon_dots_2}
    icons[3]=${icon_dots_3}
    icons[4]=${icon_dots_4}
    icons[5]=${icon_dots_5}
    icons[6]=${icon_dots_6}
    icons[7]=${icon_dots_7}
    icons[8]=${icon_dots_8}
    icons[9]=${icon_dots_9}
    icons[10]=${icon_dots_10}
    icons[${num_icons}]=${icon_dots_11}

    # Starting column of the message (0 based).
    # The spinner is printed at column 0, with 2 spaces before the message.
    #
    # S  Message
    #    ^
    #    |
    #    +--- column
    #
    local column=3

    case $1 in
        start)
            # Print the message at $column and position the cursor before the spinner.
            printf "%${column}s%s" "" "$2"
            printf '\033[%dG' "$((column - 1))"

            # Hide cursor
            tput civis

            # start spinner
            idx=1
            delay=${SPINNER_DELAY:-0.15}

            while :
            do
                printf '\b%s' "$color_white"

                idx=$((idx + 1))
                if [ $idx -gt $num_icons ]; then
                    idx=1
                fi
                printf '%s%s' "${icons[$idx]}" "$color_reset"
                sleep "$delay"
            done
            ;;
        stop)
            if [[ -z ${3} ]]; then
                x_fail "Spinner is not running"
            fi

            kill "$3" > /dev/null 2>&1

            # Set cursor as normal (visible)
            tput cnorm

            # Report success or failure to the user
            printf '\b'
            if [[ $2 -eq 0 ]]; then
                printf '%s\n' "${color_green}${on_success}${color_reset}"
            else
                printf '%s\n' "${color_red}${on_fail}${color_reset}"
            fi
            ;;
        *)
            x_fail "Invalid argument; use {start|stop}"
            ;;
    esac
}
