#!/usr/bin/env bash
# -*- mode: sh; sh-shell: bash; coding: utf-8-unix -*-

# Portable Bash bootstrap functions. OS-specific operations are host_* hooks.
# shellcheck disable=SC2154 # Callers supply bootstrap_root and bootstrap_host.

declare -A bootstrap_settings
declare bootstrap_work bootstrap_install bootstrap_cache bootstrap_max_restarts
declare bootstrap_work_fd bootstrap_install_fd
declare bootstrap_run_id bootstrap_status bootstrap_inputs bootstrap_log_file
declare bootstrap_curl bootstrap_wget bootstrap_expanded
declare bootstrap_target_inputs bootstrap_target_status bootstrap_worker_exit

# 設定キーの誤りやSHA-256不一致など、明示的に検出した不正状態を報告する。
# 理由を画面と利用可能なログへ出力し、return 1で呼び出し元へ失敗を返す。
bootstrap_fail() {
    if [[ -n ${bootstrap_log_file:-} ]]; then
        printf 'ERROR: %s\n' "$*" | bootstrap_sanitize | tee -a "$bootstrap_log_file" >&2
    else
        printf 'ERROR: %s\n' "$*" >&2
    fi

    return 1
}


# 個別に処理されず、入口で登録したERRトラップへ到達したコマンド失敗を報告する。
# 例：必要コマンドの欠落、容量不足、権限不足、実行中のファイル消失、teeの失敗。
# 終了コードと発生行を画面と利用可能なログへ出力して終了する。
# ERRの対象外となる条件式内の失敗、未定義変数・構文エラー等は捕捉しない。
bootstrap_error() {
    local code=$1 line=$2

    printf 'FAILED: Bash bootstrap, line %s (exit %s)\n' "$line" "$code" >&2
    if [[ -n ${bootstrap_log_file:-} ]]; then
        printf 'FAILED: Bash bootstrap, line %s (exit %s)\n' "$line" "$code" >> "$bootstrap_log_file"
    fi

    exit "$code"
}


bootstrap_set_utf8_locale() {
    local language=${LC_ALL:-${LC_MESSAGES:-${LANG:-C}}}

    language=${language%%[.@]*}
    [[ $language != POSIX ]] || language=C

    export LC_ALL="${language}.UTF-8"
}


bootstrap_resolve_absolute_path() {
    local value=$1

    [[ $value == /* ]] || value="$bootstrap_root/$value"
    realpath -m -- "$value"
}


# Replaced by adapters when a host needs additional path syntax.
host_resolve_path() { bootstrap_resolve_absolute_path "$1"; }


bootstrap_read_config() {
    local file=$1 override=${2-} line key value
    bootstrap_settings=(
        [WORK_ROOT]=.work
        [MSYS2_ARCHIVE_URL]=https://github.com/msys2/msys2-installer/releases/download/nightly-x86_64/msys2-base-x86_64-latest.sfx.exe
        [MSYS2_ARCHIVE_FILE]=msys2-base-x86_64-latest.sfx.exe
        [MSYS2_ARCHIVE_SHA256]=''
        [MSYS2_ENVIRONMENT]=UCRT64
        [MSYS2_UPDATE_MAX_RESTARTS]=4
    )
    local -A seen=()

    [[ -f $file ]] || { bootstrap_fail 'Config file not found'; return 1; }

    while IFS= read -r line || [[ -n $line ]]; do
        line=${line%$'\r'}
        [[ $line =~ ^[[:space:]]*(#|$) ]] && continue
        [[ $line =~ ^[[:space:]]*([A-Z0-9_]+)=(.*)$ ]] || { bootstrap_fail 'Invalid KEY=VALUE line'; return 1; }

        key=${BASH_REMATCH[1]} value=${BASH_REMATCH[2]}

        case $key in
            WORK_ROOT | MSYS2_ARCHIVE_URL | MSYS2_ARCHIVE_FILE | MSYS2_ARCHIVE_SHA256 | MSYS2_ENVIRONMENT | MSYS2_UPDATE_MAX_RESTARTS | MSYS2_INSTALL_DIR | DOWNLOAD_CACHE_DIR)
                ;;
            *)
                bootstrap_fail "Unknown config key: $key"; return 1 ;;
        esac

        [[ ! ${seen[$key]+yes} ]] || { bootstrap_fail "Duplicate config key: $key"; return 1; }
        seen[$key]=yes
        value="${value#"${value%%[![:space:]]*}"}"
        value="${value%"${value##*[![:space:]]}"}"
        bootstrap_settings[$key]=$value
    done < "$file"

    [[ -z $override ]] || bootstrap_settings[WORK_ROOT]=$override

    [[ ${bootstrap_settings[MSYS2_ENVIRONMENT]} == UCRT64 ]] || { bootstrap_fail 'Only UCRT64 is supported'; return 1; }

    value=${bootstrap_settings[MSYS2_UPDATE_MAX_RESTARTS]}
    value=${value#"${value%%[!0]*}"}
    value=${value:-0}
    if [[ ! $value =~ ^[0-9]{1,3}$ ]] || ((10#$value > 100)); then
        bootstrap_fail 'Restart limit must be 0..100'; return 1
    fi

    bootstrap_max_restarts=$((10#$value))

    value=${bootstrap_settings[MSYS2_ARCHIVE_SHA256]}
    [[ -z $value || $value =~ ^[a-fA-F0-9]{64}$ ]] || { bootstrap_fail 'Invalid SHA-256'; return 1; }

    value=${bootstrap_settings[MSYS2_ARCHIVE_URL]}
    [[ $value =~ ^https://[^/?#@[:space:]]+(/[^?#@[:space:]]*)?$ ]] || { bootstrap_fail 'Archive URL must be HTTPS without credentials, query or fragment'; return 1; }
    [[ ${bootstrap_settings[MSYS2_ARCHIVE_FILE]} =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*\.sfx\.exe$ ]] || { bootstrap_fail 'Invalid .sfx.exe filename'; return 1; }
    for key in WORK_ROOT MSYS2_INSTALL_DIR DOWNLOAD_CACHE_DIR; do
        [[ ! ${bootstrap_settings[$key]+yes} || -n ${bootstrap_settings[$key]} ]] || { bootstrap_fail "Empty path: $key"; return 1; }
    done

    bootstrap_work=$(host_resolve_path "${bootstrap_settings[WORK_ROOT]}") || return 1
    bootstrap_install=$(host_resolve_path "${bootstrap_settings[MSYS2_INSTALL_DIR]:-$bootstrap_work/msys64}") || return 1
    bootstrap_cache=$(host_resolve_path "${bootstrap_settings[DOWNLOAD_CACHE_DIR]:-$bootstrap_work/downloads}") || return 1

    [[ $bootstrap_work != / &&
       $bootstrap_work != "$bootstrap_root" &&
       $bootstrap_install != / &&
       $bootstrap_install != "$bootstrap_root" &&
       $bootstrap_install != "$bootstrap_work" &&
       $bootstrap_cache != "$bootstrap_install" &&
       $bootstrap_work != "$bootstrap_install/"* &&
       $bootstrap_root != "$bootstrap_install/"* &&
       $bootstrap_cache != "$bootstrap_install/"* ]] || {
        bootstrap_fail 'Overlapping or unsafe paths'
        return 1
    }
}


bootstrap_json_string() {
    local value=$1

    value=${value//\\/\\\\}; value=${value//\"/\\\"}; value=${value//$'\t'/\\t}

    printf '"%s"' "$value"
}


bootstrap_show_config() {
    printf '{"WorkRoot":'; bootstrap_json_string "$bootstrap_work"
    printf ',"InstallDir":'; bootstrap_json_string "$bootstrap_install"
    printf ',"CacheDir":'; bootstrap_json_string "$bootstrap_cache"
    printf ',"Environment":"UCRT64","MaxRestarts":%s}\n' "$bootstrap_max_restarts"
}


bootstrap_sanitize() { sed -E 's#https?://[^[:space:]]+#[URL]#g'; }


bootstrap_log() { printf '%s [Bash] %s\n' "$(date -Iseconds)" "$*" | tee -a "$bootstrap_log_file"; }


bootstrap_read_state() {
    local -a lines=()

    [[ -f $bootstrap_status ]] || { bootstrap_fail 'Worker did not write its state'; return 1; }

    mapfile -t lines < "$bootstrap_status"
    [[ ${#lines[@]} == 2 && ${lines[0]} == "$bootstrap_run_id" ]] || { bootstrap_fail 'Stale or invalid worker state'; return 1; }

    printf '%s\n' "${lines[1]}"
}


# 処理の流れ
# 
# 更新開始前のログ位置を記録
#   → 新しいMSYS2 Bashで更新
#   → 状態を確認
#       ├─ 更新途中でシェル終了
#       │    → コア更新完了の証拠を確認
#       │    → 新しいBashで更新を再実行
#       └─ 更新コマンドが通常終了
#            → 更新対象が残っているか確認
#                 ├─ あり：更新を再実行
#                 └─ なし：成功
bootstrap_run_updates() {
    local passes=0 restarts=0 before state delta log="$bootstrap_install/var/log/pacman.log"

    while :; do
        ((++passes <= 12)) || { bootstrap_fail 'Update did not converge after 12 passes'; return 1; }
        before=0
        [[ ! -f $log ]] || before=$(wc -l < "$log")

        host_run_worker update || return 1
        state=$(bootstrap_read_state) || return 1

        if [[ $state == update-running ]]; then
            [[ -f $log ]] || { bootstrap_fail 'Missing pacman log'; return 1; }
            delta=$(tail -n +"$((before + 1))" "$log")

            if ! grep -q '\[PACMAN\] starting core system upgrade' <<< "$delta" ||
               ! grep -q '\[ALPM\] transaction completed' <<< "$delta" ||
               ! grep -Eq '\[ALPM\] upgraded (bash|filesystem|mintty|msys2-runtime[^ ]*|pacman|pacman-mirrors) ' <<< "$delta"; then
                bootstrap_fail 'Unexpected update termination; inspect logs'; return 1
            fi

            ((++restarts <= bootstrap_max_restarts)) || { bootstrap_fail 'Core update restart limit exceeded'; return 1; }
            bootstrap_log "Core update completed; restarting ($restarts)"
            continue
        fi

        [[ $bootstrap_worker_exit == 0 && $state == update-returned ]] || { bootstrap_fail 'Full update failed'; return 1; }

        host_run_worker verify-update || return 1
        [[ $bootstrap_worker_exit == 0 ]] || { bootstrap_fail 'Update verification failed'; return 1; }
        state=$(bootstrap_read_state) || return 1
        [[ $state != full-update-completed ]] || break
    done

    bootstrap_log "Full update completed; core restarts=$restarts"
}


bootstrap_download() {
    local target=$1 url=${bootstrap_settings[MSYS2_ARCHIVE_URL]}
    local curl_command=${bootstrap_curl:-curl} wget_command=${bootstrap_wget:-wget}

    if command -v "$curl_command" >/dev/null; then
        "$curl_command" --fail --location --silent --show-error --output "$target" "$url"
    elif command -v "$wget_command" >/dev/null; then
        "$wget_command" --quiet --output-document="$target" "$url"
    else
        bootstrap_fail 'Install curl or wget for downloads'; return 1
    fi
}


bootstrap_verify_hash() {
    local actual expected=${bootstrap_settings[MSYS2_ARCHIVE_SHA256],,}

    [[ -n $expected ]] || return 0

    actual=$(sha256sum -- "$1") || return 1
    [[ ${actual%% *} == "$expected" ]] || { bootstrap_fail 'SHA-256 mismatch'; return 1; }
}


bootstrap_main() {
    local marker archive partial staging required stage run_dir timestamp

    command -v flock >/dev/null || { bootstrap_fail 'flock is required for exclusive bootstrap locks'; return 1; }
    host_require || return 1

    mkdir -p -- "$bootstrap_work/state" "$bootstrap_work/logs" "$bootstrap_work/tmp" "$bootstrap_cache" "$(dirname -- "$bootstrap_install")" || return 1

    exec {bootstrap_work_fd}> "$bootstrap_work/state/bootstrap.lock" || return 1
    flock -n "$bootstrap_work_fd" || { bootstrap_fail 'Work root is in use'; return 1; }
    exec {bootstrap_install_fd}> "$bootstrap_install.bootstrap.lock" || return 1
    flock -n "$bootstrap_install_fd" || { bootstrap_fail 'Installation is in use'; return 1; }

    timestamp=$(date +%Y%m%d-%H%M%S) || return 1
    run_dir=$(mktemp -d "$bootstrap_work/state/run.$timestamp.XXXXXX") || return 1
    bootstrap_run_id=${run_dir##*/}
    bootstrap_status="$run_dir/status"
    bootstrap_inputs="$run_dir/input"
    bootstrap_log_file="$bootstrap_work/logs/$bootstrap_run_id.log"

    bootstrap_log "Start work=$bootstrap_work install=$bootstrap_install environment=UCRT64 host=$bootstrap_host"
    bootstrap_log "Archive URL=${bootstrap_settings[MSYS2_ARCHIVE_URL]} file=${bootstrap_settings[MSYS2_ARCHIVE_FILE]}"

    # Legacy configへの警告、いずれ消す
    for required in install-msys2.sh.options install-msys2.ps1.options build-shells/setup-msys2.options build-shells/start.options; do
        [[ ! -f $bootstrap_root/$required ]] || bootstrap_log "Legacy config ignored: $required; migrate to config/"
    done

    marker="$bootstrap_install/.emacs-build-shells-managed"
    if [[ -e $bootstrap_install ]]; then
        [[ -f $marker && $(< "$marker") == msys2-bootstrap-v1 ]] || { bootstrap_fail 'Existing install directory is unmanaged'; return 1; }
    else
        archive="$bootstrap_cache/${bootstrap_settings[MSYS2_ARCHIVE_FILE]}"
        if [[ -z ${bootstrap_settings[MSYS2_ARCHIVE_SHA256]} || ! -f $archive ]]; then
            partial="$bootstrap_cache/$bootstrap_run_id.part"
            bootstrap_download "$partial" 2>&1 | bootstrap_sanitize | tee -a "$bootstrap_log_file" || return 1
            bootstrap_verify_hash "$partial" || return 1
            mv -f -- "$partial" "$archive" || return 1
        fi

        bootstrap_verify_hash "$archive" || return 1
        [[ -n ${bootstrap_settings[MSYS2_ARCHIVE_SHA256]} ]] || bootstrap_log 'WARNING: SHA-256 not specified; archive integrity is not pinned'

        timestamp=$(date +%Y%m%d-%H%M%S) || return 1
        staging=$(mktemp -d "$bootstrap_work/tmp/extract.$timestamp.XXXXXX") || return 1
        host_extract "$archive" "$staging" || { bootstrap_fail "Extraction failed; retained $staging"; return 1; }
        printf '%s' msys2-bootstrap-v1 > "$bootstrap_expanded/.emacs-build-shells-managed" || return 1
        mv -T -- "$bootstrap_expanded" "$bootstrap_install" || return 1

        # Delete only known log files; never recursively delete extracted directories.
        rm -f -- "$staging/extract.stdout" "$staging/extract.stderr"
        rmdir -- "$staging" || bootstrap_log "Retained extra extraction files: $staging"
    fi

    mkdir -p -- "$bootstrap_inputs/build-shells" "$bootstrap_inputs/config" || return 1
    cp -- "$bootstrap_root/build-shells/setup-msys2.sh" "$bootstrap_inputs/build-shells/" || return 1
    cp -- "$bootstrap_root/config/msys2-packages.conf" "$bootstrap_inputs/config/" || return 1

    host_prepare || return 1
    host_run_worker initialize || return 1
    [[ $bootstrap_worker_exit == 0 && $(bootstrap_read_state) == initialized ]] || { bootstrap_fail 'Initialization failed'; return 1; }

    bootstrap_run_updates || return 1

    for stage in packages validate; do
        host_run_worker "$stage" || return 1
        required=packages-installed
        [[ $stage != validate ]] || required=validated
        [[ $bootstrap_worker_exit == 0 && $(bootstrap_read_state) == "$required" ]] || { bootstrap_fail "$stage failed"; return 1; }
    done

    bootstrap_log 'SUCCESS: UCRT64 ready. No Emacs sources acquired or build executed.'
}
