#!/usr/bin/env bash
# -*- mode: sh; sh-shell: bash; coding: utf-8-unix -*-

set -Eeuo pipefail

declare stage root state run windows_root windows_system
declare query_exit pending name members member cmd
declare -a MSYS_PACKAGES UCRT64_PACKAGES packages
# Login profiles may override the inherited locale; normalize it before pacman.
message_locale=${LC_ALL:-${LC_MESSAGES:-${LANG:-C}}}

message_locale=${message_locale%%[.@]*}
[[ $message_locale != POSIX ]] || message_locale=C
readonly message_locale
export LC_ALL="${message_locale}.UTF-8"
readonly stage=${1:-standalone}

if [[ $stage == standalone ]]; then
    echo 'Use install-msys2.ps1 or install-msys2.sh for automatic update/restart control. No changes made.' >&2
    exit 1
fi
root=${2:?Missing repository root}
state=${3:?Missing state path}
run=${4:?Missing run ID}
readonly root state run


fail() { echo "ERROR [$stage]: $*" >&2; exit 1; }


trap 'echo "ERROR [$stage] line $LINENO (exit $?)" >&2' ERR


write_state() {
    printf '%s\n%s\n' "$run" "$1" > "$state.tmp"
    mv -- "$state.tmp" "$state"
}


[[ ${MSYSTEM:-} == UCRT64 && ${MINGW_PREFIX:-} == /ucrt64 && ${MINGW_PACKAGE_PREFIX:-} == mingw-w64-ucrt-x86_64 ]] || fail 'UCRT64 login shell required'
# The strict MSYS2 PATH omits Windows tools; pacman's core restart needs taskkill.
readonly windows_root=${SYSTEMROOT:-${SystemRoot:-C:\\Windows}}
windows_system=$(cygpath -u "$windows_root")/System32
readonly windows_system
export PATH="$PATH:$windows_system"

case $stage in
    initialize)
        write_state initialized ;;
    update)
        write_state update-running
        pacman -Suy --noconfirm
        write_state update-returned ;;
    verify-update)
        query_exit=0
        pending=$(pacman -Qu 2> "$state.query-error") || query_exit=$?

        # 更新対象なしの場合にも終了コード`1`になるため、非ゼロをすべて失敗にはしていません。
        # 終了コード・標準出力・標準エラーを合わせて判定します
        if ((query_exit > 1)) || [[ -s $state.query-error ]] || { ((query_exit == 1)) && [[ -n $pending ]]; }; then
            cat -- "$state.query-error" >&2
            fail 'Cannot query updates'
        fi
        # update対象があればupdateを継続、なければ完了
        if [[ -n $pending ]]; then
            write_state updates-pending
        else
            write_state full-update-completed
        fi ;;
    packages)
        # Trusted repository configuration, unlike the host KEY=VALUE file.
        source "$root/config/msys2-packages.conf"
        packages=()

        for name in "${MSYS_PACKAGES[@]}" "${UCRT64_PACKAGES[@]}"; do
            [[ $name =~ ^[a-zA-Z0-9@._+-]+$ ]] || fail "Invalid package: $name"
            if members=$(pacman -Sgq "$name" 2>/dev/null); then
                while IFS= read -r member; do
                    packages+=("$member")
                done <<< "$members"
            else
                pacman -Si "$name" >/dev/null || fail "Unavailable package: $name"
                packages+=("$name")
            fi
        done
        printf 'Requested packages: %s\n' "${packages[*]}"
        pacman -S --needed --noconfirm "${packages[@]}"
        pacman -Q "${packages[@]}"
        write_state packages-installed ;;
    validate)
        for cmd in gcc make git autoconf pkg-config; do
            command -v "$cmd" || fail "Missing $cmd"
        done
        [[ $(command -v gcc) == /ucrt64/bin/gcc && $(command -v pkg-config) == /ucrt64/bin/pkg-config ]] || fail 'Foreign toolchain on PATH'
        [[ $(pacman -Qoq /ucrt64/bin/gcc.exe) == mingw-w64-ucrt-x86_64-gcc ]] || fail 'Unexpected GCC owner'
        [[ $(gcc -dumpmachine) == x86_64-w64-mingw32 ]] || fail 'Unexpected GCC target'
        gcc --version
        gcc -dumpmachine
        write_state validated ;;
    *)
        fail "Unknown stage: $stage" ;;
esac
