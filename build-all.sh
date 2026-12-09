#!/usr/bin/env bash
# -*- mode: sh; sh-shell: bash; coding: utf-8-unix -*-

set -eu -o pipefail
build_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
readonly build_root
declare -a bootstrap_args=()
declare build_install build_native_script build_target_script build_status
declare build_paths build_work build_target_work
build_phase=bootstrap

while (($#)); do
    case $1 in
        --config | --work-root)
            if (($# < 2)) || [[ -z $2 ]]; then
                printf 'Missing value: %s\n' "$1" >&2
                exit 2
            fi
            bootstrap_args+=("$1" "$2")
            shift 2 ;;
        --help)
            printf '%s\n' 'Usage: bash build-all.sh [--config FILE] [--work-root DIR]'
            exit 0 ;;
        *)
            printf 'Unknown argument: %s\n' "$1" >&2
            exit 2 ;;
    esac
done

trap 'build_status=$?; printf "FAILED: %s (exit %s)\n" "$build_phase" "$build_status" >&2; exit "$build_status"' ERR
build_paths=$(bash "$build_root/install-msys2.sh" "${bootstrap_args[@]}" --print-build-paths)
build_install=${build_paths%$'\n'*}
build_work=${build_paths##*$'\n'}

build_phase=emacs-build
build_native_script=$(cygpath -w "$build_root/build-shells/build-emacs.sh")
build_target_script=$("$build_install/usr/bin/cygpath.exe" -u "$build_native_script")
build_target_work=$("$build_install/usr/bin/cygpath.exe" -u "$(cygpath -w "$build_work")")
env -u HOME -u BASH_ENV -u ENV -u SHELLOPTS -u BASHOPTS -u CDPATH \
    MSYSTEM=UCRT64 MSYS2_PATH_TYPE=strict CHERE_INVOKING=1 \
    "$build_install/usr/bin/bash.exe" --login "$build_target_script" --work-root "$build_target_work"
