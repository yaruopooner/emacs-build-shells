#!/usr/bin/env bash
# -*- mode: sh; sh-shell: bash; coding: utf-8-unix -*-

# Windows/MSYS2 operations, isolated from the portable Bash entry and helpers.
# shellcheck disable=SC2154 # Shared context is declared in bootstrap-common.sh.

host_resolve_path() {
    local value=$1

    if [[ $value =~ ^[a-zA-Z]:[\\/] || $value == \\\\* ]]; then
        value=$(cygpath -u "$value") || return 1
    fi

    bootstrap_resolve_absolute_path "$value"
}


host_require() {
    command -v cygpath >/dev/null || { bootstrap_fail 'Cygwin cygpath is required'; return 1; }
    [[ $(uname -m) == x86_64 ]] || { bootstrap_fail '64-bit x86 Cygwin is required'; return 1; }

    # Native Windows curl on PATH cannot write POSIX paths. Use Cygwin tools only.
    # shellcheck disable=SC2034 # Consumed by the portable download implementation.
    bootstrap_curl=/usr/bin/curl bootstrap_wget=/usr/bin/wget
}


host_extract() {
    local archive=$1 staging=$2 destination required

    destination=$(cygpath -w "$staging") || return 1

    # wget creates a non-executable file; verification happens before this hook.
    if [[ ! -x $archive ]]; then
        chmod u+x -- "$archive" || return 1
    fi

    "$archive" -y "-o$destination" > "$staging/extract.stdout" 2> "$staging/extract.stderr" || return 1
    bootstrap_expanded="$staging/msys64"

    for required in usr/bin/bash.exe usr/bin/pacman.exe usr/bin/cygpath.exe etc/profile; do
        [[ -f $bootstrap_expanded/$required ]] || { bootstrap_fail "Invalid extracted archive: $required"; return 1; }
    done
}


host_prepare() {
    local converter="$bootstrap_install/usr/bin/cygpath.exe" native

    for native in bash.exe cygpath.exe ps.exe; do
        [[ -f $bootstrap_install/usr/bin/$native ]] || { bootstrap_fail "Incomplete installation: $native"; return 1; }
    done

    native=$(cygpath -w "$bootstrap_inputs") || return 1
    bootstrap_target_inputs=$("$converter" -u "$native") || return 1

    native=$(cygpath -w "$bootstrap_status") || return 1
    bootstrap_target_status=$("$converter" -u "$native") || return 1
}


host_assert_idle() {
    local processes

    # MSYS2 ps sees processes belonging to this runtime; omit ps itself.
    processes=$("$bootstrap_install/usr/bin/ps.exe" -ef) || return 1
    awk 'NR > 1 && $6 !~ /\/ps(\.exe)?$/ { busy=1 } END { exit busy }' <<< "$processes"
}


host_run_worker() {
    local stage=$1 attempts=0

    host_assert_idle || { bootstrap_fail 'Other processes use this MSYS2 installation; close them and retry'; return 1; }

    rm -f -- "$bootstrap_status"
    bootstrap_log "Stage: $stage" || return 1
    bootstrap_worker_exit=0

    env -u HOME -u BASH_ENV -u ENV -u SHELLOPTS -u BASHOPTS -u CDPATH \
        MSYSTEM=UCRT64 MSYS2_PATH_TYPE=strict CHERE_INVOKING=1 \
        "$bootstrap_install/usr/bin/bash.exe" --login \
        "$bootstrap_target_inputs/build-shells/setup-msys2.sh" "$stage" \
        "$bootstrap_target_inputs" "$bootstrap_target_status" "$bootstrap_run_id" \
        2>&1 | bootstrap_sanitize | tee -a "$bootstrap_log_file" || bootstrap_worker_exit=$?

    until host_assert_idle; do
        ((++attempts <= 50)) || { bootstrap_fail 'MSYS2 processes did not exit'; return 1; }
        sleep 0.2
    done

    bootstrap_log "Stage result: $stage exit=$bootstrap_worker_exit"
}
