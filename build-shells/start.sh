#!/usr/bin/env bash
# -*- mode: sh; sh-shell: bash; coding: utf-8-unix -*-

set -Eeuo pipefail
directory=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
readonly directory

exec bash "$directory/setup-msys2.sh" standalone
