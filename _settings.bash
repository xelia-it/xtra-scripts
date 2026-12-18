# ------------------------------------------------------------------------------
# Xtra Scripts
#
# Configuration
# ------------------------------------------------------------------------------

# These settings are consumed by scripts that source this library.
# shellcheck disable=SC2034

if ! declare -F x_fail >/dev/null; then
    source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd -P)/_commons.bash"
fi

# Name of the whole project
x_xtra_scripts_name="Xtra Scripts"

# Subfolder for config file
x_xtra_script_subfolder="xtra-scripts"

# Folder for user-specific configuration files
# (analogous to /etc).
x_conf_folder_config="${XDG_CONFIG_HOME:-$HOME/.config}"

# Folder for user-specific cached data
# (analogous to /var/cache).
x_conf_folder_cache="${XDG_CACHE_HOME:-$HOME/.cache}"

# Folder for user-specific data files
# (analogous to /usr/share).
x_conf_folder_data="${XDG_DATA_HOME:-$HOME/.local/share}"

# Folder for user-specific state
# (analogous to /var/lib).
x_conf_folder_state="${XDG_STATE_HOME:-$HOME/.local/state}"

# x_read_config($parameter)
#
# Read parameter from config file.
#
x_read_config() {
    if [ -z "${1:-}" ]; then
        x_fail "Missing parameter name"
    fi
    if [ -z "${2:-}" ]; then
        x_fail "Missing default parameter value"
    fi

    local config_full_name
    config_full_name=$(x_config_full_name "$1")
    if [ ! -r "$config_full_name" ]; then
        printf '%s\n' "$2"
    else
        cat "$config_full_name"
    fi
}

x_write_config() {
    if [ -z "${1:-}" ]; then
        x_fail "Missing parameter name"
    fi
    if [ -z "${2:-}" ]; then
        x_fail "Missing parameter value"
    fi

    mkdir -p -- "$(x_config_full_path)"
    local config_full_name
    config_full_name=$(x_config_full_name "$1")
    printf '%s\n' "$2" > "$config_full_name"
}

x_config_full_path() {
    printf '%s\n' "${x_conf_folder_config}/${x_xtra_script_subfolder}"
}

x_config_full_name() {
    printf '%s\n' "${x_conf_folder_config}/${x_xtra_script_subfolder}/${1}"
}
