#!/usr/bin/env bash
# -*- mode: sh; sh-shell: bash; coding: utf-8-unix -*-

# Adapter-only integration test. Pass an initialized MSYS2 directory and cached SFX.
# No package operations or downloads; Windows-specific testing stays in this file.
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
bootstrap_install=$(host_resolve_path "${1:?Pass an initialized MSYS2 directory}")
fixture_archive=$(host_resolve_path "${2:?Pass a cached official SFX archive}")
readonly fixture_archive

mkdir -p "$bootstrap_root/.work"
timestamp=$(date +%Y%m%d-%H%M%S)
readonly timestamp
fixture=$(mktemp -d "$bootstrap_root/.work/cygwin-test.$timestamp.XXXXXX")
readonly fixture

host_require
[[ $bootstrap_curl == /usr/bin/curl && $bootstrap_wget == /usr/bin/wget ]]
cp -- "$fixture_archive" "$fixture/non-executable.sfx.exe"
chmod u-x -- "$fixture/non-executable.sfx.exe"
mkdir -p "$fixture/extract with spaces"
host_extract "$fixture/non-executable.sfx.exe" "$fixture/extract with spaces"
[[ -x $fixture/non-executable.sfx.exe ]]
[[ -f $bootstrap_expanded/etc/profile ]]
bootstrap_inputs="$fixture/input with spaces"

mkdir -p "$bootstrap_inputs/build-shells"
cat > "$bootstrap_inputs/build-shells/setup-msys2.sh" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' '警告：日本語の標準出力'
printf '%s\n' '警告：日本語の標準エラー' >&2
[[ $1 != failure ]] || exit 7
MOCK
bootstrap_run_id=adapter-test
bootstrap_status="$fixture/status"
bootstrap_log_file="$fixture/adapter.log"

host_prepare
host_run_worker success
[[ $bootstrap_worker_exit == 0 ]]
host_run_worker failure
[[ $bootstrap_worker_exit == 7 ]]
grep -qx '警告：日本語の標準出力' "$bootstrap_log_file"
grep -qx '警告：日本語の標準エラー' "$bootstrap_log_file"
printf '%s\n' 'PASS: Cygwin SFX extraction, paths with spaces, native Bash stdout/stderr and exit codes'
