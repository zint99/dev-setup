#!/usr/bin/env bash
# Run after ./prepare.sh. Use only disposable copies and a private tmux socket.
if [[ ${BASH_SOURCE[0]} != "$0" ]]; then
    printf '%s\n' '请使用 bash tests/offline.sh 运行测试，不要使用 source。' >&2
    return 1
fi
set -euo pipefail
unset CDPATH
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
root=$PWD
temp=$(mktemp -d)
trap 'rm -rf -- "$temp"' EXIT
export HOME=$temp HISTFILE=/dev/null
project="$temp/source copy"
mkdir -p "$project/bin" "$temp/mock" "$temp/offline copy"
cp prepare.sh package.sh tools.sha256 README.md activate.sh activate.csh "$project/"
cp -R config "$project/"
touch "$project/config/private"
cp bin/rg "$project/bin/"
cd "$temp"
reject() {
    if "$@" >log 2>&1; then
        printf '意外成功: %s\n' "$*" >&2
        exit 1
    fi
}
# curl succeeds but the downloaded data is corrupt. Never contact the network.
cat > mock/curl <<'MOCK'
#!/bin/bash
while [[ $1 != -o ]]; do shift; done
printf corrupt > "$2"
MOCK
chmod +x mock/curl
export PATH="$temp/mock:$PATH"
reject "$project/prepare.sh"
grep -q 'SHA-256' log
[[ -f "$project/bin/rg" && ! -e "$project/bin/fd" ]]
reject "$project/package.sh"

cp "$root"/bin/{fd,fzf,tmux} "$project/bin/"
cp -R "$root/licenses" "$project/"
touch "$project/bin/extra" "$project/licenses/private"
"$project/prepare.sh" --package
archive=dev-setup-v0.1-linux-x86_64.tar.gz
(cd "$project/dist" && sha256sum -c "$archive.sha256")
before=$(sha256sum "$project/dist/$archive")
chmod -x "$project/bin/fd"
reject "$project/package.sh"
chmod +x "$project/bin/fd"
printf unexpected >> "$project/bin/fd"
reject "$project/prepare.sh"
reject "$project/package.sh"
[[ $(sha256sum "$project/dist/$archive") == "$before" ]]

cd "$temp/offline copy"
tar -xzf "$project/dist/$archive"
[[ ! -e dev-setup/config/private && ! -e dev-setup/bin/extra && ! -e dev-setup/licenses/private ]]
(cd dev-setup && sha256sum -c --quiet tools.sha256)
for path in activate.csh config/{bashrc,zshrc,tcshrc,vimrc,tmux.conf}; do
    [[ -r dev-setup/$path ]]
done
original=$PATH
source ./dev-setup/activate.sh
for tool in rg fd fzf tmux; do
    [[ $(command -v "$tool") == "$PWD/dev-setup/bin/$tool" ]]
done
rg -q 'dev-setup' dev-setup/README.md
[[ $(fd '^activate[.]sh$' dev-setup) == dev-setup/activate.sh ]]
[[ $(printf 'one\ntwo\n' | fzf --filter two) == two ]]
# All sockets and user configuration belong to this disposable HOME.
printf '%s\n' 'set nonumber' > "$HOME/.vimrc"
if command -v vim >/dev/null; then
    dev_vim -n -es -c 'if !&number || !&smartcase | cquit | endif' -c 'qa!'
    grep -qx 'set nonumber' "$HOME/.vimrc"
fi
unset TMUX
export TMUX_TMPDIR=$temp
printf '%s\n' 'set -g history-limit 3333' > "$HOME/.tmux.conf"
tmux -L default -f "$HOME/.tmux.conf" new-session -d -s original 'sleep 30'
dev_tmux new-session -d -s smoke 'sleep 30'
dev_tmux has-session -t smoke
[[ $(dev_tmux show-options -gv history-limit) == 20000 ]]
[[ $(tmux -L default show-options -gv history-limit) == 3333 ]]
tmux -L default has-session -t original
dev_tmux kill-server
tmux -L default kill-server
grep -qx 'set -g history-limit 3333' "$HOME/.tmux.conf"
dev_deactivate
[[ $PATH == "$original" ]]
printf 'PASS offline Bash %s\n' "$BASH_VERSION"
