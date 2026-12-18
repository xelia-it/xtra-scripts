#!/usr/bin/env bash

# ------------------------------------------------------------------------------
# Xtra Scripts
#
# Build Emacs from source
#
# Run it inside an Emacs source tree: configures, builds and installs Emacs
# in a folder chosen by the user.
# ------------------------------------------------------------------------------

set -e

# Colors are initialized by a sourced helper library.
# shellcheck disable=SC2154

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd -P)"
source "$SOURCE_DIR/_colors.bash"
source "$SOURCE_DIR/_commons.bash"

x_print_title "Install emacs from source"

# ------------------------------------------------------------------------------
# Settings

# For Debian 12
build_packages=(
    build-essential autoconf automake texinfo gnutls-bin
)
dev_packages=(
    libgtk-3-dev xorg-dev libncurses-dev
    libjansson-dev libgccjit-12-dev libgnutls28-dev
    libxml2-dev libharfbuzz-dev libtree-sitter-dev libwebkit2gtk-4.0-dev
    librsvg2-dev libpoppler-glib-dev
    libxpm-dev libjpeg-dev libgif-dev libtiff-dev libpng-dev libgif-dev libtiff-dev
    libmagickwand-dev libmagickcore-dev
)
install_path=/opt/emacs

# Dev packages installed by this script (as opposed to already present);
# only these are purged again after the build
newly_installed_dev_packages=()

# ------------------------------------------------------------------------------
# Functions

function usage() {
    echo "Usage: $(basename "$0") [-h | -? | --help]"
    echo
    echo "Where:"
    echo "  -h | -? | --help  - shows this help screen"
}

function check_emacs_source() {
    if ! [ -x ./configure ]; then
        x_fail "this folder seems not contain Emacs sources"
    fi

    local num_of_emacs_words
    num_of_emacs_words=$(grep -c "GNU Emacs" .gitignore)
    if [ "$num_of_emacs_words" -eq 0 ]; then
        x_fail "this folder seems not contain Emacs sources"
    fi

    echo
    x_print_success "It seems to be Emacs source"
    echo
}

function ask_install_path() {
    local requested_path
    printf 'Where should Emacs be installed? [%s] ' "$install_path" >&2
    read -r requested_path \
        || x_fail "Could not read the installation path"
    if [ -n "$requested_path" ]; then
        install_path=$requested_path
    fi
    x_print_info "Emacs will be installed in $install_path"
    echo
}

function build_emacs() {
    # For Debian 12
    sudo apt install -y "${build_packages[@]}"

    echo
    x_print_success "Build packages installed"
    echo

    newly_installed_dev_packages=()
    local pkg
    for pkg in "${dev_packages[@]}"; do
        dpkg -s "$pkg" > /dev/null 2>&1 || newly_installed_dev_packages+=("$pkg")
    done

    sudo apt install -y "${dev_packages[@]}"

    echo

    x_print_success "Development packages installed"
    echo

    ./configure --prefix="$install_path" \
                --with-native-compilation --with-tree-sitter  --with-imagemagick \
                --with-mailutils   --without-pop \
                CFLAGS="-O2 -march=native -pipe"

    echo
    x_print_success "Configuration done"
    echo

    make -j"$(nproc)" VERBOSE=1

    echo
    x_print_success "Build complete"
    echo

    sudo make install

    x_print_success "Install complete"
    echo

    if [ "${#newly_installed_dev_packages[@]}" -gt 0 ]; then
        sudo apt purge -y "${newly_installed_dev_packages[@]}"
    fi

    echo
    x_print_success "Cleanup complete"
    echo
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

    ask_install_path
    x_ensure_user_is_root
    check_emacs_source
    build_emacs
}

main "$@"
