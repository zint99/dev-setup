#!/usr/bin/env bash
# Prepare pinned upstream builds for Linux x86_64. Run, do not source.
if [[ ${BASH_SOURCE[0]} != "$0" ]]; then
    printf '%s\n' '请直接运行 ./prepare.sh，不要使用 source。' >&2
    return 1
fi
set -euo pipefail
unset CDPATH
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
fail() { printf 'prepare: %s\n' "$*" >&2; exit 1; }
[[ $# == 0 || ( $# == 1 && $1 == --package ) ]] || fail '用法: ./prepare.sh [--package]'
[[ $(uname -s) == Linux && $(uname -m) == x86_64 ]] || fail '仅支持 Linux x86_64'
[[ ! -L bin && ! -L licenses ]] || fail 'bin 和 licenses 不能是软链接'
[[ -f tools.sha256 && ! -L tools.sha256 ]] || fail '缺少普通文件 tools.sha256'

# A previous manual installation is reusable only when it matches the pin.
complete=yes
while read -r digest path; do
    [[ $path =~ ^(bin|licenses)/[A-Za-z0-9_.-]+$ ]] || fail "无效路径 $path"
    [[ ! -L $path ]] || fail "拒绝使用软链接 $path"
    if [[ -e $path ]]; then
        [[ -f $path ]] && printf '%s  %s\n' "$digest" "$path" | sha256sum -c --quiet - ||
            fail "$path 与固定版本不符，请先备份并移走该文件"
        [[ $path != bin/* || -x $path ]] || fail "请先执行 chmod u+x $path"
    else
        complete=no
    fi
done < tools.sha256

fetch() {
    local url=$1 hash=$2 dest=$3
    printf '下载 %s\n' "${url##*/}"
    curl -q -fsSL --proto '=https' --proto-redir '=https' --retry 2 \
        --connect-timeout 15 --max-time 180 -o "$dest" "$url" || fail "下载失败 $url"
    printf '%s  %s\n' "$hash" "$dest" | sha256sum -c --quiet - || fail "SHA-256 不匹配 $url"
}

check_versions() {
    local dir=$1 tool
    for tool in rg fd fzf; do
        "$dir/bin/$tool" --version || fail "$tool 无法启动"
    done
    "$dir/bin/tmux" -V || fail 'tmux 无法启动'
}

if [[ $complete == no ]]; then
    command -v curl >/dev/null || fail '联网准备需要 curl'
    stage=$(mktemp -d .prepare.XXXXXXXX)
    trap 'rm -rf -- "$stage"' EXIT
    mkdir "$stage/bin" "$stage/licenses"

    rg=ripgrep-16.0.0-x86_64-unknown-linux-musl
    fetch "https://github.com/BurntSushi/ripgrep/releases/download/16.0.0/$rg.tar.gz" \
        54268ab4643c00a290a29b0086066d64b3f56236dd805ec64629a86f9bd29fd0 "$stage/rg.tgz"
    tar -xOzf "$stage/rg.tgz" "$rg/rg" > "$stage/bin/rg"
    tar -xOzf "$stage/rg.tgz" "$rg/LICENSE-MIT" > "$stage/licenses/rg-MIT"

    fd=fd-v10.5.2-x86_64-unknown-linux-musl
    fetch "https://github.com/sharkdp/fd/releases/download/v10.5.2/$fd.tar.gz" \
        7e2d07fa2b8807642aaec67b7e2972a9fbe4db26fcb340a7372392db42b26694 "$stage/fd.tgz"
    tar -xOzf "$stage/fd.tgz" "$fd/fd" > "$stage/bin/fd"
    tar -xOzf "$stage/fd.tgz" "$fd/LICENSE-MIT" > "$stage/licenses/fd-MIT"

    fetch https://github.com/junegunn/fzf/releases/download/v0.76.0/fzf-0.76.0-linux_amd64.tar.gz \
        7eb7b8db41cd3d996979cc816e79221613aa841ab895943b4156fca44177d4a5 "$stage/fzf.tgz"
    tar -xOzf "$stage/fzf.tgz" fzf > "$stage/bin/fzf"
    fetch https://raw.githubusercontent.com/junegunn/fzf/v0.76.0/LICENSE \
        a296f423c0d30ce3581435e78e7e36c5fe73984a882d8720c72e713b4593588b "$stage/licenses/LICENSE.fzf"

    fetch https://github.com/tmux/tmux-builds/releases/download/v3.8a/tmux-3.8a-linux-x86_64.tar.gz \
        246a351ab97115f5ed73b76e34cf483e7fdfbee36ba0b1d2ccac6b3210b59c20 "$stage/tmux.tgz"
    tar -xOzf "$stage/tmux.tgz" tmux > "$stage/bin/tmux"
    fetch https://github.com/tmux/tmux-builds/releases/download/v3.8a/LICENSES.tar.gz \
        8ca7257508bc598d9688cc1fe86fe50bf22666ebf700eff09bf9ddb293155753 "$stage/licenses.tgz"
    tar -xzf "$stage/licenses.tgz" -C "$stage/licenses" \
        ./COPYING.tmux ./COPYING.ncurses ./COPYRIGHT.musl ./LICENSE.libevent ./LICENSE.utf8proc

    chmod 755 "$stage"/bin/*
    (cd "$stage" && sha256sum -c --quiet ../tools.sha256)
    check_versions "$stage" >/dev/null
    mkdir -p bin licenses
    while read -r digest path; do
        [[ -e $path ]] || mv -nT -- "$stage/$path" "$path"
    done < tools.sha256
fi
sha256sum -c --quiet tools.sha256
check_versions .
printf '准备完成 %s/bin\n' "$PWD"
if [[ ${1-} == --package ]]; then
    bash ./package.sh
fi
