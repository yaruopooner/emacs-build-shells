#!/usr/bin/env bash
# -*- mode: sh; sh-shell: bash; coding: utf-8-unix -*-

# OS-neutral entry. Native platform operations are selected through host adapters.
set -Eeuo pipefail
readonly bootstrap_started_at=$SECONDS
bootstrap_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
readonly bootstrap_root

declare bootstrap_host
config_file=config/msys2.conf
work_override=''
validate_only=false
print_install_dir=false
print_build_paths=false

# shellcheck source=build-shells/bootstrap-common.sh
source "$bootstrap_root/build-shells/bootstrap-common.sh"
bootstrap_set_utf8_locale

while (($#)); do
    case $1 in
        --config | --work-root)
            (($# >= 2)) && [[ -n $2 ]] || { bootstrap_fail "Missing value: $1"; exit 2; }
            if [[ $1 == --config ]]; then
                config_file=$2
            else
                work_override=$2
            fi
            shift 2 ;;
        --validate-config)
            validate_only=true; shift ;;
        --print-install-dir)
            print_install_dir=true
            shift ;;
        --print-build-paths)
            print_build_paths=true
            shift ;;
        --help)
            printf '%s\n' 'Usage: bash install-msys2.sh [--config FILE] [--work-root DIR] [--validate-config | --print-install-dir]' 'MSYS2 provisioning currently supports Cygwin hosts. Config inspection also works on Linux.'
            exit 0 ;;
        *)
            bootstrap_fail "Unknown argument: $1"; exit 2 ;;
    esac
done
bootstrap_host=$(uname -s)
readonly bootstrap_host

case $bootstrap_host in
    CYGWIN*)
        # shellcheck source=build-shells/host/cygwin.sh
        source "$bootstrap_root/build-shells/host/cygwin.sh" ;;
    *)
        if [[ $validate_only != true ]]; then
            bootstrap_fail "MSYS2 provisioning is not implemented for $bootstrap_host. Native Linux provisioning is a future phase; no changes made."
            exit 1
        fi ;;
esac
config_file=$(host_resolve_path "$config_file")
bootstrap_read_config "$config_file" "$work_override"
if [[ $validate_only == true ]]; then
    bootstrap_show_config
    exit 0
fi

trap 'bootstrap_error "$?" "$LINENO"' ERR
trap 'if [[ -n ${bootstrap_log_file:-} ]]; then
    bootstrap_log "Elapsed time: $((SECONDS - bootstrap_started_at)) s" >&2 || :
fi' EXIT
if [[ $print_build_paths == true ]]; then
    bootstrap_main >&2
    printf '%s\n' "$bootstrap_install" "$bootstrap_work"
elif [[ $print_install_dir == true ]]; then
    bootstrap_main >&2
    printf '%s\n' "$bootstrap_install"
else
    bootstrap_main
fi
