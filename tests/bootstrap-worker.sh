#!/usr/bin/env bash
# -*- mode: sh; sh-shell: bash; coding: utf-8-unix -*-

# Offline tests of worker state transitions and package resolution.
set -Eeuo pipefail

declare fixture CALLS before timestamp
export PATH="/usr/bin:$PATH"
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
readonly root

mkdir -p "$root/.work"
timestamp=$(date +%Y%m%d-%H%M%S)
readonly timestamp
fixture=$(mktemp -d "$root/.work/worker-test.$timestamp.XXXXXX")
readonly fixture

mkdir -p "$fixture/bin" "$fixture/config"
cat > "$fixture/bin/pacman" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$CALLS"
if [[ -n ${EXPECTED_LOCALE:-} ]]; then
    [[ ${LC_ALL:-} == "$EXPECTED_LOCALE" && $(locale charmap) == UTF-8 ]] || exit 8
    printf '%s\n' '警告：日本語の標準出力' >&1
    printf '%s\n' '警告：日本語の標準エラー' >&2
fi
case $1 in
    -Suy) exit "${UPDATE_EXIT:-0}" ;;
    -Qu)
        if [[ -n ${QUERY_ERROR:-} ]]; then echo 'query failed' >&2; exit 1; fi
        [[ -n ${PENDING:-} ]] || exit 1; printf '%s' "$PENDING" ;;
    -Sgq) [[ $2 == toolchain ]] && { echo gcc-package; echo pkgconf-package; exit 0; }; exit 1 ;;
    -Si) [[ $2 != missing ]] ;;
    -S|-Q) exit 0 ;;
    *) exit 9 ;;
esac
MOCK
chmod +x "$fixture/bin/pacman"
export PATH="$fixture/bin:$PATH" CALLS="$fixture/calls"
readonly CALLS
export MSYSTEM=UCRT64 MINGW_PREFIX=/ucrt64 MINGW_PACKAGE_PREFIX=mingw-w64-ucrt-x86_64


worker() { bash "$root/build-shells/setup-msys2.sh" "$1" "$fixture" "$fixture/state" test-run; }


worker initialize
grep -qx initialized "$fixture/state"
worker update
grep -qx update-returned "$fixture/state"
# LC_ALL takes precedence; a separate LC_MESSAGES is honored otherwise.
LC_ALL=ja_JP.SJIS EXPECTED_LOCALE=ja_JP.UTF-8 worker update > "$fixture/locale.out" 2> "$fixture/locale.err"

grep -qx '警告：日本語の標準出力' "$fixture/locale.out"
grep -qx '警告：日本語の標準エラー' "$fixture/locale.err"
LC_ALL='' LC_MESSAGES=ja_JP.SJIS LANG=C EXPECTED_LOCALE=ja_JP.UTF-8 worker update > "$fixture/locale.out" 2> "$fixture/locale.err"
LC_ALL=POSIX EXPECTED_LOCALE=C.UTF-8 worker update > "$fixture/locale.out" 2> "$fixture/locale.err"
worker verify-update
grep -qx full-update-completed "$fixture/state"
PENDING='bash 1 -> 2' worker verify-update

grep -qx updates-pending "$fixture/state"
if QUERY_ERROR=1 worker verify-update; then
    echo 'Query failure ignored'
    exit 1
fi
if UPDATE_EXIT=3 worker update; then
    echo 'Update failure ignored'
    exit 1
fi
grep -qx update-running "$fixture/state"
printf '%s\n' 'MSYS_PACKAGES=(git)' 'UCRT64_PACKAGES=(toolchain)' > "$fixture/config/msys2-packages.conf"
worker packages
grep -qx packages-installed "$fixture/state"
grep -q -- '-S --needed --noconfirm git gcc-package pkgconf-package' "$CALLS"
printf '%s\n' 'MSYS_PACKAGES=(missing)' 'UCRT64_PACKAGES=()' > "$fixture/config/msys2-packages.conf"
if worker packages; then
    echo 'Missing package accepted'
    exit 1
fi
if MSYSTEM=MINGW64 worker initialize; then
    echo 'Wrong environment accepted'
    exit 1
fi
if worker unknown; then
    echo 'Unknown stage accepted'
    exit 1
fi
before=$(wc -l < "$CALLS")
readonly before

if bash "$root/build-shells/start.sh"; then
    echo 'Legacy start unexpectedly succeeded'
    exit 1
fi
[[ $(wc -l < "$CALLS") == "$before" ]] || { echo 'Legacy start invoked pacman'; exit 1; }
echo 'PASS: MSYS2 worker state, failures, packages, safe legacy entry and UTF-8 locales'
