#!/usr/bin/env bash
# -*- mode: sh; sh-shell: bash; coding: utf-8-unix -*-

set -Eeuo pipefail

gccjit_script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
readonly gccjit_script_dir


gccjit_fail() {
    printf 'list-gccjit-files: %s\n' "$*" >&2
    exit 1
}


gccjit_resolve_file() {
    local path

    path=$(cygpath -au -- "$1")
    path=$(realpath -e -- "$path") || gccjit_fail "Missing traced file: $1"
    [[ -f $path && $path == /ucrt64/* ]] || gccjit_fail "Expected a UCRT64 file: $1"
    printf '%s\n' "${path#/ucrt64/}"
}


gccjit_list_files() (
    local work timestamp line path imports dll index=0 helpers=0 inputs=0
    local helper_pattern='^[[:blank:]]+"?(.+\.[eE][xX][eE])"?[[:blank:]]'
    local -a binaries=()
    local -A scanned=()

    # libgccjitの依存関係を調査するためにgccjit-probe.cを一時フォルダでビルドして実行
    # 実行結果のtraceファイルをパースする
    [[ ${MSYSTEM:-} == UCRT64 ]] || gccjit_fail 'Run in the MSYS2 UCRT64 shell.'
    export LC_ALL=C PATH=/ucrt64/bin:/usr/bin
    unset GCC_EXEC_PREFIX COMPILER_PATH LIBRARY_PATH
    timestamp=$(date +%Y%m%d-%H%M%S)
    work=$(mktemp -d "${TMPDIR:-/tmp}/gccjit.$timestamp.XXXXXX")
    # echo "$work"
    trap 'rm -rf -- "$work"' EXIT
    cd -- "$work"
    export TMP="$(cygpath -aw .)" TEMP="$(cygpath -aw .)"

    gcc "$gccjit_script_dir/gccjit-probe.c" -o probe.exe -lgccjit
    if ! ./probe.exe >trace 2>&1 || [[ ! -s sample.dll ]]; then
        cat trace >&2
        gccjit_fail 'The JIT probe failed to generate its DLL.'
    fi

    # GCC traces the assembler and collect2. Resolve the subordinate linker
    # through the same GCC installation, since collect2 need not print its path.
    path=$(gcc -print-prog-name=ld)
    binaries+=("$(gccjit_resolve_file "$path")")
    while IFS= read -r line; do
        line=${line%$'\r'}
        if [[ $line =~ $helper_pattern ]]; then
            path=$(gccjit_resolve_file "${BASH_REMATCH[1]}")
            binaries+=("$path")
            helpers=$((helpers + 1))
        elif [[ $line =~ ^[[:alpha:]]:[/\\] ]]; then
            path=$(cygpath -au -- "$line")
            if [[ $path == "$work/"* ]]; then
                continue
            fi
            gccjit_resolve_file "$line" >>files
            inputs=$((inputs + 1))
        fi
    done <trace
    ((helpers && inputs)) || gccjit_fail 'Expected helper commands and linker inputs in the JIT trace.'

    imports=$(objdump -p probe.exe | awk '/DLL Name:/ {print $3}')
    while IFS= read -r dll; do
        if [[ ${dll,,} == libgccjit*.dll ]]; then
            binaries+=("bin/$dll")
            break
        fi
    done <<< "$imports"
    [[ ${dll,,} == libgccjit*.dll ]] || gccjit_fail 'Missing libgccjit import in probe.exe.'

    while ((index < ${#binaries[@]})); do
        path=${binaries[index]}
        index=$((index + 1))
        if [[ -v scanned[$path] ]]; then
            continue
        fi
        scanned[$path]=1
        printf '%s\n' "$path" >>files
        imports=$(objdump -p "/ucrt64/$path" | awk '/DLL Name:/ {print $3}')
        while IFS= read -r dll; do
            if [[ -f /ucrt64/bin/$dll ]]; then
                binaries+=("bin/$dll")
            fi
        done <<< "$imports"
    done
    sort -u files
)


gccjit_list_files "$@"
