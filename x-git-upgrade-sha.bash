#!/usr/bin/env bash

# ------------------------------------------------------------------------------
# Xtra Scripts
#
# Upgrade a Git repo from SHA-1 to SHA-256 object format
#
# Converts a Git repo, in place, from SHA-1 to SHA-256 and keeps the old
# repo as a backup. The new remote must be an empty SHA-256 repo.
#
# Expected layout (main worktree holds the .git folder):
#
#   <project>/
#       develop/            <- main worktree, contains .git
#       OLD-SHA1.git/       <- created by this script (bare backup, SHA-1)
#
# The remote URLs (origin, ...) are preserved. The remote repository must be
# a NEW EMPTY repo created with the SHA-256 object format.
# ------------------------------------------------------------------------------

set -eo pipefail

# Colors and icons are initialized by sourced helper libraries.
# shellcheck disable=SC2154

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd -P)"
source "$SOURCE_DIR/_colors.bash"
source "$SOURCE_DIR/_commons.bash"
source "$SOURCE_DIR/_settings.bash"

x_print_title "Git SHA-1 to SHA-256 upgrade"

# ------------------------------------------------------------------------------
# Settings

project_folder=$(pwd)
branch=""
assume_yes="n"
backup_name="OLD-SHA1.git"

# Filled by check_repo
git_dir=""
main_wt=""
root=""

# Temporary repo; retained if rollback cannot complete
new_dir=""
new_dir_created="n"
old_repo_moved="n"
new_repo_installed="n"
swapped="n"

# ------------------------------------------------------------------------------
# Functions

function usage() {
    echo "Usage: $(basename "$0") [-p <folder>] [-b <branch>] [-y] [-h | -? | --help]"
    echo
    echo "Converts the current SHA-1 repo to SHA-256, in place."
    echo "The old repo is kept as <project>/${backup_name}."
    echo
    echo "Where:"
    echo "  -p <folder>     - any folder inside the repo or its worktrees (default: current)"
    echo "  -b <branch>     - branch to check out after the upgrade"
    echo "                    (default: the one currently checked out)"
    echo "  -y              - assume 'yes' to all confirmations (except force push)"
    echo "  -h | -? | --help - shows this help screen"
}

# confirm($message)
#
# Ask a yes/no question (default no). Returns 0 on yes.
# $2 = "force" ignores the -y flag.
function confirm() {
    if [ "$assume_yes" = "y" ] && [ "${2:-}" != "force" ]; then
        return 0
    fi
    x_confirm "$1"
}

function abort_if_no() {
    confirm "$1" "${2:-}" || { echo; x_fail "Aborted"; }
    echo
}

function cleanup_on_exit() {
    local exit_status=$?
    trap - EXIT

    if [ "$swapped" = "n" ]; then
        local rollback_ok="y"

        if [ "$new_repo_installed" = "y" ]; then
            if [ -e "$new_dir" ] || ! mv "$git_dir" "$new_dir"; then
                x_print_error "Could not move the incomplete SHA-256 repo from $git_dir; keeping recovery files."
                rollback_ok="n"
            fi
        fi

        if [ "$old_repo_moved" = "y" ]; then
            if [ "$rollback_ok" = "y" ] && mv "$root/$backup_name" "$git_dir"; then
                if git --git-dir="$git_dir" config core.bare false &&
                   git -C "$main_wt" reset --quiet; then
                    x_print_info "Original repository restored at $git_dir"
                else
                    x_print_error "Original repo is back at $git_dir, but its worktree could not be fully restored."
                    rollback_ok="n"
                fi
            else
                x_print_error "Could not restore the original repo; recovery copy retained at $root/$backup_name."
                rollback_ok="n"
            fi
        fi

        if [ "$rollback_ok" = "y" ] && [ "$new_dir_created" = "y" ] && [ -d "$new_dir" ]; then
            if ! rm -rf -- "$new_dir"; then
                x_print_error "Could not remove temporary repo at $new_dir."
                exit_status=1
            fi
        fi
    fi
    exit "$exit_status"
}
trap cleanup_on_exit EXIT

# Locate the repo, and make sure we start from the main worktree.
function check_repo() {
    cd "$project_folder" || x_fail "Folder not found: $project_folder"

    git rev-parse --git-dir > /dev/null 2>&1 || x_fail "Not a Git repo: $project_folder"

    # Works from a secondary worktree too: the common dir is always the main .git
    git_dir=$(git rev-parse --path-format=absolute --git-common-dir)

    if [ "$(basename "$git_dir")" != ".git" ] || \
       [ "$(git --git-dir="$git_dir" config --bool core.bare || echo false)" = "true" ]; then
        x_fail "Unsupported layout: expected the main .git inside the main worktree ($git_dir)"
    fi

    main_wt=$(dirname "$git_dir")
    root=$(dirname "$main_wt")

    local format
    format=$(git --git-dir="$git_dir" rev-parse --show-object-format)
    if [ "$format" != "sha1" ]; then
        x_fail "Repository is already $format"
    fi

    x_print_info "Main worktree: ${color_white}${main_wt}${color_reset}"
    x_print_info "Project root:  ${color_white}${root}${color_reset}"
    echo

    [ ! -e "$root/$backup_name" ] || x_fail "$root/$backup_name already exists"

    # Secondary worktrees would be left pointing to the old repo
    local others
    others=$(git --git-dir="$git_dir" worktree list --porcelain | grep '^worktree ' | grep -vxF "worktree $main_wt" || true)
    if [ -n "$others" ]; then
        echo "${others//worktree /    }"
        echo
        x_fail "Secondary worktrees found. Remove them (git worktree remove) and recreate them after the upgrade"
    fi

    # Branch to restore
    if [ -z "$branch" ]; then
        branch=$(git -C "$main_wt" symbolic-ref -q --short HEAD || true)
    fi
    [ -n "$branch" ] || x_fail "Detached HEAD: specify the branch with -b"
    git --git-dir="$git_dir" show-ref --verify --quiet "refs/heads/$branch" \
        || x_fail "Local branch not found: $branch"

    # Clean state
    if [ -n "$(git -C "$main_wt" status --porcelain --untracked-files=no)" ]; then
        x_fail "Uncommitted changes in $main_wt: commit or stash them first"
    fi
    local op
    for op in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD rebase-merge rebase-apply; do
        [ ! -e "$git_dir/$op" ] || x_fail "Operation in progress ($op): complete or abort it first"
    done
}

# Submodules cannot survive: gitlinks reference SHA-1 commits.
function check_submodules() {
    local count
    count=$(git --git-dir="$git_dir" log --branches --tags --raw --no-abbrev --no-renames -m \
        | grep -cE '^:(160000 [0-7]{6}|[0-7]{6} 160000) ' || true)
    if [ "$count" -gt 0 ] || [ -f "$main_wt/.gitmodules" ]; then
        x_fail "Submodules found (in history or .gitmodules). Remove or upgrade them first, then retry"
    fi
    x_print_info "Submodules:  none ${color_green}${icon_check_mark}${color_reset}"
}

function check_signatures() {
    local commits tags
    commits=$(git --git-dir="$git_dir" rev-list --branches --tags --header \
        | grep -acE '^gpgsig' || true)
    tags=$(git --git-dir="$git_dir" for-each-ref --format='%(contents)' refs/tags \
        | grep -cE 'BEGIN (PGP|SSH|SIGNED)' || true)
    if [ "$commits" -gt 0 ] || [ "$tags" -gt 0 ]; then
        x_print_warning "Signed commits: $commits, signed tags: $tags. Signatures will be removed."
        abort_if_no "Continue without signatures?"
    else
        x_print_info "Signatures:  none ${color_green}${icon_check_mark}${color_reset}"
    fi
}

function warn_and_confirm() {
    echo
    x_print_warning "Commit hashes will ALL change. Hashes quoted in commit messages, issues and"
    x_print_warning "pull requests will keep pointing to the old (now unreachable) hashes."
    x_print_warning "Only branches and tags are migrated: PRs, issues, stars, forks, releases and"
    x_print_warning "other GitHub data belong to the OLD repository and are NOT migrated."
    if git --git-dir="$git_dir" rev-parse -q --verify refs/stash > /dev/null; then
        x_print_warning "Stash entries are not migrated (they stay in ${backup_name})."
    fi
    x_print_warning "Hooks and local config (except remotes, branch upstreams and user.*) are not copied."
    echo
    abort_if_no "Proceed with the upgrade?"
}

# Build the new SHA-256 repo in a temp folder, then verify it.
function build_new_repo() {
    new_dir="$root/.NEW-SHA256.git"
    [ ! -e "$new_dir" ] || x_fail "$new_dir already exists (leftover of a previous run?)"

    git init --quiet --bare --object-format=sha256 "$new_dir"
    new_dir_created="y"
    git --git-dir="$new_dir" symbolic-ref HEAD "refs/heads/$branch"

    local opts=(--signed-tags=strip --reencode=no)
    local fast_export_help
    fast_export_help=$(git fast-export -h 2>&1 || true)
    if grep -q -- '--signed-commits' <<< "$fast_export_help"; then
        opts+=(--signed-commits=strip)
    fi

    x_print_info "Rewriting history..."
    git --git-dir="$git_dir" fast-export "${opts[@]}" --branches --tags \
        | git --git-dir="$new_dir" fast-import --quiet
    echo

    x_print_info "Verifying..."
    local old_n new_n what
    for what in rev-list refs/heads refs/tags; do
        case "$what" in
            rev-list)
                old_n=$(git --git-dir="$git_dir" rev-list --count --branches --tags)
                new_n=$(git --git-dir="$new_dir" rev-list --count --branches --tags)
                ;;
            *)
                old_n=$(git --git-dir="$git_dir" for-each-ref "$what" | wc -l)
                new_n=$(git --git-dir="$new_dir" for-each-ref "$what" | wc -l)
                ;;
        esac
        if [ "$old_n" != "$new_n" ]; then
            x_fail "Mismatch in '$what': old=$old_n new=$new_n"
        fi
    done
    git --git-dir="$new_dir" fsck --full --no-progress
    [ "$(git --git-dir="$new_dir" rev-parse --show-object-format)" = "sha256" ] \
        || x_fail "New repo is not SHA-256"
    x_print_success "Commits, branches, tags and integrity verified"
    echo
}

# Replace .git with the new repo; the old one becomes the bare backup.
function swap_repos() {
    x_print_info "Swapping repositories..."

    local old_config
    old_config=$(git --git-dir="$git_dir" config --local --get-regexp '^(remote|branch|user)\.' || true)

    mv "$git_dir" "$root/$backup_name"
    old_repo_moved="y"
    git --git-dir="$root/$backup_name" config core.bare true
    mv "$new_dir" "$git_dir"
    new_repo_installed="y"

    git --git-dir="$git_dir" config core.bare false

    local key value
    while read -r key value; do
        [ -n "$key" ] || continue
        git --git-dir="$git_dir" config --local --add "$key" "$value"
    done <<< "$old_config"

    # Build the index from HEAD, working files are untouched
    git -C "$main_wt" reset --quiet

    if [ -n "$(git -C "$main_wt" status --porcelain --untracked-files=no)" ]; then
        x_print_error "Working tree differs from HEAD after upgrade. Old repo: $root/$backup_name"
        exit 1
    fi
    swapped="y"
    x_print_success "Working tree matches ${branch}"
    echo
}

function push_to_remote() {
    cd "$main_wt"

    if ! git remote get-url origin > /dev/null 2>&1; then
        x_print_info "No 'origin' remote: nothing to push"
        return
    fi

    x_print_info "Remote origin: ${color_white}$(git remote get-url origin)${color_reset}"
    echo

    local refs force=()
    if ! refs=$(git ls-remote --heads origin 2>&1); then
        echo "$refs"
        echo
        x_print_warning "Cannot read the remote. If it is SHA-1, create a NEW EMPTY repository with the"
        x_print_warning "SHA-256 object format and the same URL (rename or delete the old one first)."
        x_print_warning "Then run: git push --all -u origin && git push origin --tags"
        return
    fi

    # A SHA-256 client lists 64-hex hashes only if the server is SHA-256 too
    if [ -n "$refs" ] && ! echo "$refs" | awk '{ exit (length($1) == 64 ? 0 : 1) }'; then
        x_print_warning "The remote repository is SHA-1. Create a NEW EMPTY repository with the SHA-256"
        x_print_warning "object format and the same URL (rename or delete the old one first)."
        x_print_warning "Then run: git push --all -u origin && git push origin --tags"
        return
    fi

    if [ -n "$refs" ]; then
        x_print_warning "The remote is NOT empty: its branches and tags will be OVERWRITTEN."
        abort_if_no "Force push to origin?" force
        force=(--force)
    else
        confirm "Push all branches and tags to origin?" || { x_print_warning "Push skipped"; return; }
        echo
    fi

    if ! git push "${force[@]}" --all -u origin || ! git push "${force[@]}" origin --tags; then
        echo
        x_print_warning "Push failed. If the remote is SHA-1, create a NEW EMPTY repository with the"
        x_print_warning "SHA-256 object format and the same URL (rename or delete the old one first)."
        x_print_warning "Then run: git push --all -u origin && git push origin --tags"
        return
    fi
    git fetch --quiet origin
    echo
}

# ------------------------------------------------------------------------------
# Main

function main() {
    x_handle_help_option "$@"
    while getopts ":h?yp:b:" arg ; do
        case $arg in
            p)
                project_folder=${OPTARG}
                ;;
            b)
                branch=${OPTARG}
                ;;
            y)
                assume_yes="y"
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

    x_print_subtitle "Checks"
    check_repo
    check_submodules
    check_signatures
    warn_and_confirm

    x_print_subtitle "Upgrade"
    build_new_repo
    swap_repos

    x_print_subtitle "Push"
    push_to_remote

    x_print_success "Complete"
    echo
    x_print_info "Old SHA-1 repo kept in: $root/$backup_name"
    x_print_info "To roll back: rm -rf $main_wt/.git && mv $root/$backup_name $main_wt/.git && git -C $main_wt config core.bare false"
}

main "$@"
