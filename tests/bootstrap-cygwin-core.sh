#!/usr/bin/env bash
# -*- mode: sh; sh-shell: bash; coding: utf-8-unix -*-

# Optional live adapter test: cached old official SFX, isolated root, real updates.
# Requires network. It never installs Emacs or runs the build script.
# shellcheck disable=SC2016 # pacman expands literal $arch and $repo at runtime.
set -Eeuo pipefail

declare bootstrap_root fixture_archive fixture timestamp
[[ $(uname -s) == CYGWIN* ]] || { echo 'This adapter test requires Cygwin.' >&2; exit 1; }
bootstrap_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
readonly bootstrap_root

# shellcheck source=build-shells/bootstrap-common.sh
source "$bootstrap_root/build-shells/bootstrap-common.sh"
# shellcheck source=build-shells/host/cygwin.sh
source "$bootstrap_root/build-shells/host/cygwin.sh"
bootstrap_set_utf8_locale
fixture_archive=$(host_resolve_path "${1:?Pass a cached old official SFX archive}")
readonly fixture_archive

mkdir -p "$bootstrap_root/.work"
timestamp=$(date +%Y%m%d-%H%M%S)
readonly timestamp
fixture=$(mktemp -d "$bootstrap_root/.work/cygwin-core.$timestamp.XXXXXX")
readonly fixture

mkdir -p "$fixture/extract" "$fixture/input/build-shells" "$fixture/input/config"
host_extract "$fixture_archive" "$fixture/extract"
bootstrap_install=$bootstrap_expanded

# Use the primary mirror only inside this disposable fixture for reproducibility.
printf '%s\n' 'Server = https://repo.msys2.org/msys/$arch/' > "$bootstrap_install/etc/pacman.d/mirrorlist.msys"
printf '%s\n' 'Server = https://repo.msys2.org/mingw/$repo/' > "$bootstrap_install/etc/pacman.d/mirrorlist.mingw"
bootstrap_inputs="$fixture/input"

cp "$bootstrap_root/build-shells/setup-msys2.sh" "$bootstrap_inputs/build-shells/"
cp "$bootstrap_root/config/msys2-packages.conf" "$bootstrap_inputs/config/"
bootstrap_status="$fixture/status"
bootstrap_run_id=core-live
bootstrap_log_file="$fixture/core.log"
bootstrap_max_restarts=4

host_prepare
host_run_worker initialize
[[ $bootstrap_worker_exit == 0 && $(bootstrap_read_state) == initialized ]]
bootstrap_run_updates
[[ $(bootstrap_read_state) == full-update-completed ]]
grep -q 'Core update completed; restarting' "$bootstrap_log_file" || { echo 'Fixture had no core update; choose an older archive'; exit 1; }
printf 'PASS: actual Bash-controlled core restart and full update; log=%s\n' "$bootstrap_log_file"
