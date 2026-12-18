Xtra Scripts
============

[![CI](https://github.com/xelia-it/xtra-scripts/actions/workflows/ci.yml/badge.svg)](https://github.com/xelia-it/xtra-scripts/actions/workflows/ci.yml)

Xtra Scripts is a collection of bash scripts to automate daily tasks.

## Requirements

* a _bash_ interpreter
* some external command line tools: _grep_, _sed_, _which_, _sort_, _uniq_
* _git_ for the Git-related scripts

Some scripts need extra tools (for example _pg_dump_ for the Rails backup or
_docker_ for the system cleanup): run `x-doctor.bash` to see what is missing.

It's recommended to use it inside a Linux machine.
We tested it in Debian 11, Debian 12 and Debian 13.

## Quick start

Clone the repo in your preferred folder, then add the folder to your bash
initialization script.

```bash
# ~/.bashrc

export PATH=$PATH:<your script path>
```

Every script supports `-h`, `-?` or `--help` to show its usage.

## Scripts

| Script | Description |
|--------|-------------|
| `x-doctor.bash` | Shows version, user folders, projects root and missing external tools |
| `x-projects.bash` | Lists the Git projects under the projects root and jumps into the chosen one |
| `x-git-maintenance.bash` | Shows repo statistics (`-i`) or runs cleanup and maintenance (`-c`) |
| `x-git-upgrade-sha.bash` | Converts a Git repo from SHA-1 to SHA-256, keeping the old repo as a backup |
| `x-show-tags.bash` | Lists the Git tags of the current repo |
| `x-release-branch.bash` | Creates `release/vX.Y` branches and `rel`/`ver` tags in repos that maintain older versions (not used by this repo) |
| `x-system-clean.bash` | Frees disk space (apt, journal, thumbnails, Docker, pip, npm) |
| `x-backup-rails-app.bash` | Backs up the database and the storage folder of a Rails app |
| `x-restore-rails-app.bash` | Restores a Rails app from those backups |
| `x-log-extract-mime.bash` | Extracts base64 MIME attachments from a log or email file |
| `x-build-emacs-from-scratch.bash` | Configures, builds and installs Emacs from its source tree |
| `x-prompt.bash` | Colored bash prompt with the Git branch; to be _sourced_ from `~/.bashrc` |

Files starting with `_` (`_colors.bash`, `_commons.bash`, `_icons.bash`,
`_settings.bash`, `_spinner.bash`) are shared libraries, not scripts to run.

## Releases

* `develop` is the development branch.
* `main` always holds the latest stable release.
* A release is published by merging `develop` into `main` and tagging the
  merge commit `vX.Y.Z` (for example `v1.0.0`).

### Maintaining older versions

We do not support fixes for older versions.
Please ensure to update to latest stable release.

## License

The library is licensed under the commercial-friendly [MIT license](./LICENSE.MIT).
