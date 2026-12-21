#!/usr/bin/env bash
# Offline only. Build from a private allowlisted copy, never from the whole tree.
if [[ ${BASH_SOURCE[0]} != "$0" ]]; then
    printf '%s\n' '请直接运行 ./package.sh，不要使用 source。' >&2
    return 1
fi
set -euo pipefail
unset CDPATH
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
fail() { printf 'package: %s\n' "$*" >&2; exit 1; }
[[ $# == 0 ]] || fail '用法: ./package.sh'
[[ ! -L bin && ! -L licenses && ! -L dist ]] || fail 'bin、licenses 和 dist 不能是软链接'
archive=dev-setup-v0.1-linux-x86_64.tar.gz
mkdir -p dist
for path in "dist/$archive" "dist/$archive.sha256"; do
    [[ ! -L $path && ( ! -e $path || -f $path ) ]] || fail "无法写入 $path"
done
stage=$(mktemp -d dist/.package.XXXXXXXX)
trap 'rm -rf -- "$stage"' EXIT
out=$stage/dev-setup
mkdir -p "$out/bin" "$out/licenses" "$out/config"
[[ ! -L config ]] || fail 'config 不能是软链接'

for path in activate.sh activate.csh README.md tools.sha256 config/{bashrc,zshrc,tcshrc,vimrc,tmux.conf}; do
    [[ -f $path && ! -L $path ]] || fail "缺少普通文件 $path"
    install -m 644 "$path" "$out/$path"
done
while read -r digest path; do
    [[ $path =~ ^(bin|licenses)/[A-Za-z0-9_.-]+$ ]] || fail "无效路径 $path"
    [[ -f $path && ! -L $path ]] || fail "缺少普通文件 $path，请先运行 ./prepare.sh"
    mode=644
    if [[ $path == bin/* ]]; then
        [[ -x $path ]] || fail "$path 不可执行"
        mode=755
    fi
    install -m "$mode" "$path" "$out/$path"
done < "$out/tools.sha256"

(
    cd "$out"
    sha256sum -c --quiet tools.sha256
    for tool in rg fd fzf tmux; do
        [[ -x bin/$tool ]] || fail "清单缺少 bin/$tool"
    done
    cd ..
    tar --owner=0 --group=0 --numeric-owner -czf "$archive" dev-setup
    sha256sum "$archive" > "$archive.sha256"
)
mv -fT "$stage/$archive" "dist/$archive"
mv -fT "$stage/$archive.sha256" "dist/$archive.sha256"
printf '离线包 %s/dist/%s\n校验文件 %s/dist/%s.sha256\n' "$PWD" "$archive" "$PWD" "$archive"
