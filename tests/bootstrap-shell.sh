#!/usr/bin/env bash
# -*- mode: sh; sh-shell: bash; coding: utf-8-unix -*-

# Portable offline tests; no Windows paths, PowerShell, MSYS2, or network required.
# shellcheck disable=SC2016 # Literal substitution syntax verifies non-evaluation.
set -Eeuo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
readonly root
readonly bootstrap_root=$root
declare fixture invalid bootstrap_host scenario update_calls timestamp

mkdir -p "$root/.work"
timestamp=$(date +%Y%m%d-%H%M%S)
readonly timestamp
fixture=$(mktemp -d "$root/.work/shell-test.$timestamp.XXXXXX")
readonly fixture

# shellcheck source=build-shells/bootstrap-common.sh
source "$root/build-shells/bootstrap-common.sh"


expect_failure() {
    if bash "$root/install-msys2.sh" --config "$1" --validate-config > "$fixture/error.log" 2>&1; then
        echo 'Invalid config accepted' >&2; exit 1
    fi
}


printf '# comment\r\nWORK_ROOT=.work/space folder\r\n' > "$fixture/config"
bash "$root/install-msys2.sh" --config "$fixture/config" --work-root .work/argument --validate-config > "$fixture/result"
grep -Fq '/.work/argument"' "$fixture/result"
for invalid in 'UNKNOWN=1' 'MSYS2_ENVIRONMENT=MINGW64' 'MSYS2_ARCHIVE_SHA256=bad' 'MSYS2_UPDATE_MAX_RESTARTS=-1' 'MSYS2_ARCHIVE_FILE=../bad.sfx.exe' 'MSYS2_ARCHIVE_URL=http://example.invalid/a.sfx.exe' 'WORK_ROOT='; do
    printf '%s\n' "$invalid" > "$fixture/invalid"
    expect_failure "$fixture/invalid"
done
printf 'WORK_ROOT=a\nWORK_ROOT=b\n' > "$fixture/invalid"
expect_failure "$fixture/invalid"
printf '%s\n' 'WORK_ROOT=.work/$(touch injected)' > "$fixture/config"
bash "$root/install-msys2.sh" --config "$fixture/config" --validate-config > "$fixture/result"
grep -Fq '$(touch injected)' "$fixture/result"
[[ ! -e $root/injected ]]
# Simulate Linux dispatch even when these tests run on Cygwin.
mkdir -p "$fixture/bin"
printf '#!/usr/bin/env bash\nprintf "Linux\\n"\n' > "$fixture/bin/uname"
chmod +x "$fixture/bin/uname"
PATH="$fixture/bin:$PATH" bash "$root/install-msys2.sh" --validate-config > "$fixture/result"

if PATH="$fixture/bin:$PATH" bash "$root/install-msys2.sh" --work-root "$fixture/must-not-exist" > "$fixture/linux.log" 2>&1; then
    echo 'Unsupported provisioning was accepted'; exit 1
fi
[[ ! -e $fixture/must-not-exist ]]
grep -Fq 'Native Linux provisioning is a future phase' "$fixture/linux.log"
# A host can pin POSIX-capable downloaders instead of an incompatible PATH tool.
cat > "$fixture/bin/fake-wget" <<'MOCK'
#!/usr/bin/env bash
[[ $1 == --quiet && $2 == --output-document=* ]] || exit 9
printf 'downloaded fixture' > "${2#--output-document=}"
MOCK
chmod +x "$fixture/bin/fake-wget"
bootstrap_read_config "$root/config/msys2.conf"
bootstrap_curl="$fixture/missing-curl" bootstrap_wget="$fixture/bin/fake-wget" bootstrap_download "$fixture/download-check"

[[ $(< "$fixture/download-check") == 'downloaded fixture' ]]
# Test the common orchestration using host hooks, without a platform directory tree.
printf 'WORK_ROOT=%s\n' "$fixture/environment" > "$fixture/config"
bootstrap_read_config "$fixture/config"


host_require() { :; }


# Download runs in a pipeline subshell, so persist its call count separately.
bootstrap_download() { printf 'fixture archive' > "$1"; printf 'download\n' >> "$fixture/downloads"; }


host_extract() { bootstrap_expanded="$2/expanded"; mkdir -p "$bootstrap_expanded"; }


host_prepare() { :; }


host_run_worker() {
    bootstrap_worker_exit=0
    local state

    case $1 in
        initialize)
            state=initialized ;;
        update)
            state=update-returned ;;
        verify-update)
            state=full-update-completed ;;
        packages)
            state=packages-installed ;;
        validate)
            state=validated ;;
        *)
            return 1 ;;
    esac

    printf '%s\n%s\n' "$bootstrap_run_id" "$state" > "$bootstrap_status"
}


readonly bootstrap_host='test'

bootstrap_main > "$fixture/bootstrap.log"
[[ $(bootstrap_read_state) == validated ]]
# Release this process's locks before testing a repeat run.
exec {bootstrap_work_fd}>&-
exec {bootstrap_install_fd}>&-
bootstrap_main >> "$fixture/bootstrap.log"
[[ $(wc -l < "$fixture/downloads") == 1 ]]
printf 'wrong-run\nvalidated\n' > "$bootstrap_status"
if bootstrap_read_state; then
    echo 'Stale state accepted'
    exit 1
fi
printf 'fixture archive' > "$fixture/archive"
bootstrap_settings[MSYS2_ARCHIVE_SHA256]=$(printf 'a%.0s' {1..64})
if bootstrap_verify_hash "$fixture/archive"; then
    echo 'Wrong hash accepted'
    exit 1
fi
# The orchestration must stop before extraction when a pinned cache is invalid.
exec {bootstrap_work_fd}>&-
exec {bootstrap_install_fd}>&-
printf 'WORK_ROOT=%s\nDOWNLOAD_CACHE_DIR=%s\nMSYS2_ARCHIVE_SHA256=%s\n' "$fixture/hash-work" "$fixture/environment/downloads" "${bootstrap_settings[MSYS2_ARCHIVE_SHA256]}" > "$fixture/config"
bootstrap_read_config "$fixture/config"
if bootstrap_main >> "$fixture/bootstrap.log" 2>&1; then
    echo 'Main ignored SHA mismatch'
    exit 1
fi
[[ ! -e $bootstrap_install ]]
exec {bootstrap_work_fd}>&-
exec {bootstrap_install_fd}>&-
mkdir -p "$bootstrap_install"
if bootstrap_main >> "$fixture/bootstrap.log" 2>&1; then
    echo 'Main accepted unmanaged directory'
    exit 1
fi
# Committed core updates are retried in a fresh host call; crashes are not.
scenario=restart; update_calls=0


host_run_worker() {
    bootstrap_worker_exit=0

    if [[ $1 == update ]]; then
        ((update_calls+=1))
        mkdir -p "$bootstrap_install/var/log"
        if [[ $scenario != normal ]]; then
            printf '%s\nupdate-running\n' "$bootstrap_run_id" > "$bootstrap_status"
            bootstrap_worker_exit=137
            printf '[PACMAN] starting core system upgrade\n' >> "$bootstrap_install/var/log/pacman.log"
            if [[ $scenario != crash ]]; then
                printf '[ALPM] upgraded bash (old -> new)\n[ALPM] transaction completed\n' >> "$bootstrap_install/var/log/pacman.log"
            fi

            [[ $scenario != restart ]] || scenario=normal
        else
            printf '%s\nupdate-returned\n' "$bootstrap_run_id" > "$bootstrap_status"
        fi
    else
        printf '%s\nfull-update-completed\n' "$bootstrap_run_id" > "$bootstrap_status"
    fi
}


bootstrap_run_updates >> "$fixture/bootstrap.log"
[[ $update_calls == 2 ]]
scenario=limit; update_calls=0; bootstrap_max_restarts=1
if bootstrap_run_updates >> "$fixture/bootstrap.log" 2>&1; then
    echo 'Restart limit ignored'
    exit 1
fi
[[ $update_calls == 2 ]]
scenario=crash
if bootstrap_run_updates >> "$fixture/bootstrap.log" 2>&1; then
    echo 'Uncommitted update accepted'
    exit 1
fi
printf '%s\n' 'PASS: portable configuration, Linux dispatch, extraction hooks, reuse, hashing, state and restarts'
