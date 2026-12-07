#!/usr/bin/env bash
# -*- mode: sh; sh-shell: bash; coding: utf-8-unix -*-

set -Eeuo pipefail

build_script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
readonly build_script_dir


build_fail() {
    printf 'build-emacs: %s\n' "$*" >&2
    exit 1
}


build_download_file() {
    local uri=$1 destination=$2

    curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
        --output "$destination" -- "$uri"
}


build_acquire_source() {
    local ref=$1

    if [[ $BUILD_FROM == archive ]]; then
        build_download_file "$EMACS_ARCHIVE_URI" "$run_dir/source.tar"
        build_download_file "${EMACS_ARCHIVE_URI}.sig" "$run_dir/source.tar.sig"
        build_download_file 'https://ftp.gnu.org/gnu/gnu-keyring.gpg' "$run_dir/gnu-keyring.gpg"

        mkdir -- "$run_dir/gnupg"
        gpgv --homedir "$run_dir/gnupg" --keyring "$run_dir/gnu-keyring.gpg" \
            "$run_dir/source.tar.sig" "$run_dir/source.tar"
        mkdir -- "$source_dir"
        tar -xf "$run_dir/source.tar" --strip-components=1 -C "$source_dir"
    else
        git init --quiet "$source_dir"
        git -C "$source_dir" config core.autocrlf false
        git -C "$source_dir" fetch --no-tags --depth=1 -- "$EMACS_GIT_REPOSITORY" "$ref"
        git -C "$source_dir" checkout --quiet --detach FETCH_HEAD
        git -C "$source_dir" rev-parse HEAD
    fi
}


build_install_emacs() (
    cd -- "$source_dir"

    if [[ $version == emacs-31.1 || $ref == refs/tags/emacs-31.1 ]]; then
        patch --batch --forward --fuzz=0 -p1 < "$build_script_dir/emacs-31.1-ucrt64-dlls.patch"
        patch --batch --forward --fuzz=0 -p1 < "$build_script_dir/emacs-31.1-lisp-make-errors.patch"
    fi

    if [[ -n $EMACS_PATCH_URI ]]; then
        build_download_file "$EMACS_PATCH_URI" "$run_dir/emacs.patch"
        patch --batch --forward -p"$EMACS_PATCH_STRIP" < "$run_dir/emacs.patch"
    fi

    if [[ $BUILD_FROM == repository || -n $EMACS_PATCH_URI || ! -f configure ]]; then
        ./autogen.sh
    fi

    CC=/ucrt64/bin/gcc PKG_CONFIG=/ucrt64/bin/pkg-config CFLAGS="$ADDITIONAL_CFLAGS" \
        ./configure --prefix="$install_dir" "${ADDITIONAL_CONFIGURE_OPTIONS[@]}"

    # Release archives ship up-to-date .elc files.  For AOT, let make
    # rebuild them in dependency order, including the preloaded libraries.
    if [[ $BUILD_FROM == archive ]] && grep -Eq '^NATIVE_COMPILATION_AOT *= *yes$' lisp/Makefile; then
        find lisp -type f -name '*.elc' -exec touch -t 197001020000 {} +
    fi
    make "${ADDITIONAL_MAKE_OPTIONS[@]}"
    make install
)


build_copy_dlls() {
    local bin=$install_dir/bin
    local dll
    local -a files=()

    build_copy_imported_dlls "$bin" "$bin"/*.exe "$bin"/*.dll
    build_write_dynamic_library_alist "$run_dir/dynamic-library-alist.txt"

    while IFS= read -r dll; do
        [[ $dll =~ ^[[:alnum:]_.+-]+\.dll$ ]] || build_fail "Invalid DLL name: $dll"
        if [[ -f /ucrt64/bin/$dll && ! -e $bin/$dll ]]; then
            cp -- "/ucrt64/bin/$dll" "$bin/"
            printf 'Copied DLL (dynamic-library-alist): %s -> %s\n' "/ucrt64/bin/$dll" "$bin/$dll"
            files+=("$bin/$dll")
        fi
    done < "$run_dir/dynamic-library-alist.txt"

    build_copy_imported_dlls "$bin" "${files[@]}"
}


build_copy_imported_dlls() {
    local bin=$1 file dll imports index=0
    shift
    local -a files=("$@")

    while ((index < ${#files[@]})); do
        file=${files[index]}
        index=$((index + 1))
        if [[ ! -f $file ]]; then
            continue
        fi

        imports=$(/ucrt64/bin/objdump -p "$file" | awk '/DLL Name:/ { print $3 }')
        while IFS= read -r dll; do
            if [[ $dll =~ ^[[:alnum:]_.+-]+\.[dD][lL][lL]$ && -f /ucrt64/bin/$dll && ! -e $bin/$dll ]]; then
                cp -- "/ucrt64/bin/$dll" "$bin/"
                printf 'Copied DLL (PE import of %s): %s -> %s\n' "$file" "/ucrt64/bin/$dll" "$bin/$dll"
                files+=("$bin/$dll")
            fi
        done <<< "$imports"
    done
}


# Windows版emacs.exeは標準出力へ書き込むときに、LFがCRLFに変換される
# なので出力結果を利用する場合はCR削除が必要
build_write_dynamic_library_alist() {
    local destination=$1

    PATH=/usr/bin "$install_dir/bin/emacs.exe" --batch -Q --eval '
        (progn
          (unless (and (boundp (quote dynamic-library-alist)) dynamic-library-alist)
            (error "Emacs did not initialize dynamic-library-alist"))
          (dolist (entry dynamic-library-alist)
            (dolist (dll (cdr entry))
              (princ dll)
              (terpri))))' | sed 's/\r$//' > "$destination.tmp"
    mv -- "$destination.tmp" "$destination"
}


build_copy_gccjit_toolchain() (
    local destination=$1 manifest=$run_dir/gccjit-files.txt file
    local -a files

    cd -- /ucrt64
    bash "$build_script_dir/list-gccjit-files.sh" > "$manifest"
    mapfile -t files < "$manifest"
    ((${#files[@]})) || build_fail 'The JIT file list is empty.'
    mkdir -p -- "$destination"
    for file in "${files[@]}"; do
        cp --parents -- "$file" "$destination/"
        printf 'Copied gccjit file: %s -> %s\n' "/ucrt64/$file" "$destination/$file"
    done
)


build_read_package_name() {
    local source=$1 release

    if [[ $BUILD_FROM == archive ]]; then
        printf '%s\n' "$version"
        return
    fi

    release=$(sed -n 's/^AC_INIT(\[GNU Emacs\], *\[\([^]]*\)\].*/\1/p' "$source/configure.ac")
    [[ $release =~ ^[0-9]+([.][0-9]+)+([[:alnum:].+-]*)$ ]] || build_fail "Invalid Emacs version in $source/configure.ac"
    printf 'emacs-%s\n' "$release"
}


build_main() {
    local work_root=$1 reuse=$2 options_file cache_key marker latest= changed= remote_head
    local BUILD_FROM=archive
    local EMACS_ARCHIVE_URI=https://ftp.gnu.org/gnu/emacs/emacs-31.1.tar.xz
    local EMACS_GIT_REPOSITORY=https://github.com/emacs-mirror/emacs.git
    local EMACS_CHECKOUT_TAG= EMACS_CHECKOUT_BRANCH= EMACS_PATCH_URI= EMACS_PATCH_STRIP=0
    local ADDITIONAL_CFLAGS=-O2
    local -a ADDITIONAL_CONFIGURE_OPTIONS=(--without-dbus --without-compress-install)
    local -a ADDITIONAL_MAKE_OPTIONS=(-j4)
    local BUILD_WORK_DIR=$build_script_dir/../.work/emacs
    local version ref= run_dir source_dir install_dir tool timestamp
    local -a tools=(make tar curl awk sed)

    shift 2
    (( $# <= 1 )) || build_fail 'Expected at most one options file. See --help.'
    options_file=${1:-$build_script_dir/../config/emacs-build.conf}
    [[ ${MSYSTEM:-} == UCRT64 && ${MINGW_PREFIX:-} == /ucrt64 && ${MINGW_PACKAGE_PREFIX:-} == mingw-w64-ucrt-x86_64 ]] ||
        build_fail 'Run after bootstrap in an MSYS2 UCRT64 login shell.'
    [[ $(command -v gcc) == /ucrt64/bin/gcc && $(command -v pkg-config) == /ucrt64/bin/pkg-config &&
        $(gcc -dumpmachine) == x86_64-w64-mingw32 && -x /ucrt64/bin/objdump ]] ||
        build_fail 'UCRT64 GCC, pkg-config and binutils are required.'

    # The options file is trusted Bash, the same format as the legacy file.
    [[ -f $options_file ]] || build_fail "Options file not found: $options_file"
    source "$(realpath -- "$options_file")"
    if [[ -n $work_root ]]; then
        BUILD_WORK_DIR=$work_root/emacs
    fi

    case $BUILD_FROM in
        archive)
            version=${EMACS_ARCHIVE_URI##*/}
            [[ $version =~ ^(emacs-[[:alnum:]][[:alnum:].+-]*)\.tar\.(xz|gz|bz2)$ ]] ||
                build_fail 'Expected an emacs-<version>.tar.xz, .tar.gz or .tar.bz2 URL.'
            version=${BASH_REMATCH[1]}
            tools+=(gpgv)
            ;;
        repository)
            if [[ -n $EMACS_CHECKOUT_TAG && -z $EMACS_CHECKOUT_BRANCH ]]; then
                ref=refs/tags/$EMACS_CHECKOUT_TAG
            elif [[ -n $EMACS_CHECKOUT_BRANCH && -z $EMACS_CHECKOUT_TAG ]]; then
                ref=refs/heads/$EMACS_CHECKOUT_BRANCH
            else
                build_fail 'Specify exactly one Git tag or branch.'
            fi
            git check-ref-format "$ref" || build_fail "Invalid Git ref: $ref"
            version=emacs-git
            tools+=(git autoconf)
            ;;
        *)
            build_fail "Unsupported source type: $BUILD_FROM"
            ;;
    esac
    if [[ $version == emacs-31.1 || $ref == refs/tags/emacs-31.1 ]]; then
        tools+=(patch)
    fi
    if [[ -n $EMACS_PATCH_URI ]]; then
        [[ $EMACS_PATCH_STRIP =~ ^[0-9]+$ ]] || build_fail 'EMACS_PATCH_STRIP must be a nonnegative integer.'
        tools+=(patch autoconf)
    fi
    for tool in "${tools[@]}"; do
        command -v "$tool" >/dev/null || build_fail "Missing command: $tool"
    done

    [[ -n $BUILD_WORK_DIR ]] || build_fail 'BUILD_WORK_DIR must not be empty.'
    mkdir -p -- "$BUILD_WORK_DIR"
    timestamp=$(date +%Y%m%d-%H%M%S)
    run_dir=$(mktemp -d "$(cd -- "$BUILD_WORK_DIR" && pwd -P)/$version.$timestamp.XXXXXX")
    source_dir=$run_dir/source
    local package_name
    install_dir=
    printf 'Build directory: %s\n' "$run_dir"
    trap 'printf "build-emacs: command failed at line %s (exit %s)\n" "$LINENO" "$?" >&2' ERR

    # Include the effective options as the trusted config can use environment variables.
    cache_key=$({
        sha256sum -- "$options_file" "$build_script_dir/emacs-31.1-ucrt64-dlls.patch" \
            "$build_script_dir/emacs-31.1-lisp-make-errors.patch"
        declare -f build_acquire_source build_install_emacs build_read_package_name
        declare -p BUILD_FROM EMACS_ARCHIVE_URI EMACS_GIT_REPOSITORY ref EMACS_PATCH_URI EMACS_PATCH_STRIP \
            ADDITIONAL_CFLAGS ADDITIONAL_CONFIGURE_OPTIONS ADDITIONAL_MAKE_OPTIONS
        gcc -dumpfullversion
    } | sha256sum)
    if [[ $reuse == true ]]; then
        for marker in "$BUILD_WORK_DIR"/"$version".*/build-cache.key; do
            if [[ -f $marker && $(<"$marker") == "$cache_key" && ( -z $latest || $marker -nt $latest ) ]]; then
                latest=$marker
            fi
        done
        if [[ -n $latest ]]; then
            local cached_dir=${latest%/*}
            if [[ -d $cached_dir/source && -f $cached_dir/install-cache/bin/emacs.exe ]]; then
                # ビルド済みで、source内に前回作成したbuild-cache.keyより新しいファイルがあればビルド後に更新されたとみなす
                changed=$(find "$cached_dir/source" -newer "$latest" -print -quit)
                if [[ -z $changed && $BUILD_FROM == repository ]]; then
                    remote_head=$(git ls-remote --exit-code -- "$EMACS_GIT_REPOSITORY" "$ref" "${ref}^{}")
                    remote_head=$(awk 'END {print $1}' <<< "$remote_head")
                    if [[ $remote_head != "$(git -C "$cached_dir/source" rev-parse HEAD)" ]]; then
                        changed=$ref
                    fi
                fi
                if [[ -z $changed ]]; then
                    printf 'Reusing installed build: %s\n' "$cached_dir"
                    package_name=$(build_read_package_name "$cached_dir/source")
                    install_dir=$run_dir/$package_name
                    cp -a -- "$cached_dir/install-cache" "$install_dir"
                else
                    printf 'Cached source changed: %s (building from configured source)\n' "$changed"
                fi
            fi
        fi
    fi
    if [[ ! -d $install_dir ]]; then
        build_acquire_source "$ref"
        package_name=$(build_read_package_name "$source_dir")
        install_dir=$run_dir/$package_name
        build_install_emacs
        [[ -f $install_dir/bin/emacs.exe ]] || build_fail 'Installed emacs.exe was not found.'
        cp -a -- "$install_dir" "$run_dir/install-cache"
        printf '%s\n' "$cache_key" > "$run_dir/build-cache.key.tmp"
        mv -- "$run_dir/build-cache.key.tmp" "$run_dir/build-cache.key"
    fi
    [[ -f $install_dir/bin/emacs.exe ]] || build_fail 'Installed emacs.exe was not found.'
    build_copy_dlls
    build_copy_gccjit_toolchain "$install_dir/gccjit/ucrt64"
    PATH=/usr/bin "$install_dir/bin/emacs.exe" --batch -Q --eval '(princ emacs-version)'
    printf '\n'
    tar --hard-dereference -czf "$run_dir/$package_name.tar.gz.tmp" -C "$run_dir" "$package_name"
    mv -- "$run_dir/$package_name.tar.gz.tmp" "$run_dir/$package_name.tar.gz"
    printf 'Installed: %s\nArchive: %s\n' "$install_dir" "$run_dir/$package_name.tar.gz"
}


build_run_with_log() {
    local work_root='' reuse=false log_dir log_file timestamp
    local started_at=$SECONDS
    local -a positional=()

    while (($#)); do
        case $1 in
            --help)
                printf 'Usage: bash %s [--work-root DIR] [--reuse-build] [options-file]\n' "${0##*/}"
                return
                ;;
            --work-root)
                [[ -n ${2:-} && $2 != --* ]] || build_fail 'Missing value: --work-root'
                work_root=$2
                shift
                ;;
            --reuse-build)
                reuse=true
                ;;
            --*)
                build_fail "Unknown option: $1"
                ;;
            *)
                positional+=("$1")
                ;;
        esac
        shift
    done

    log_dir=${work_root:-$build_script_dir/../.work}/emacs-logs
    mkdir -p -- "$log_dir"
    timestamp=$(date +%Y%m%d-%H%M%S)
    log_file=$(mktemp -- "$(cd -- "$log_dir" && pwd -P)/build-emacs.$timestamp.XXXXXX.log")
    {
        trap 'printf "Elapsed time: %s s\n" "$((SECONDS - started_at))"' EXIT
        printf 'Build log: %s\n' "$log_file"
        build_main "$work_root" "$reuse" "${positional[@]}"
    } 2>&1 | tee -- "$log_file"
}


build_run_with_log "$@"
