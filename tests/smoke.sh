# Run with: bash tests/smoke.sh [path/to/rg]
if [[ ${BASH_SOURCE[0]} != "$0" ]]; then
    printf '%s\n' '请使用 bash tests/smoke.sh 运行测试，不要使用 source。' >&2
    return 1
fi
set -eu
project=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
rg_bin=${1:-$project/bin/rg}
if [[ $# == 0 && ! -f $rg_bin ]]; then rg_bin=$(type -P rg || true); fi
if [[ ! -f $rg_bin || ! -x $rg_bin ]]; then
    printf '%s\n' '请提供可执行的 rg 路径。' >&2
    exit 1
fi

temp=$(mktemp -d)
trap 'rm -rf -- "$temp"' EXIT
export HOME=$temp HISTFILE=/dev/null
for copy in "$HOME/one copy" "$HOME/two copy"; do
    mkdir -p "$copy/bin"
    cp -R "$project/config" "$copy/"
    cp "$project/activate.sh" "$copy/"
    cp -- "$rg_bin" "$copy/bin/rg"
    cp -- "$project"/bin/{fd,fzf,tmux} "$copy/bin/"
done
cd "$HOME"
printf '%s\n' 'untouched' > .bashrc

# An explicit success marker also catches a sourced file that exits the shell.
result=$(bash --noprofile --norc -ic '
    set -u
    fail() { printf "FAIL: %s\n" "$*" >&2; exit 1; }
    clean() {
        [[ ${PATH-} == "$original" && $PWD == "$HOME" ]] || fail "PATH/PWD"
        ! alias dev_ll &>/dev/null || fail "dev_ll"
        for name in dev_deactivate dev_vim dev_tmux; do
            ! declare -F "$name" >/dev/null || fail "$name"
        done
        ! compgen -A variable DEV_SETUP_ >/dev/null || fail "variables"
        ! compgen -A function DEV_SETUP_ >/dev/null || fail "functions"
    }
    reject() {
        if source "$1" 2>error; then fail "accepted $1"; fi
        [[ $(<error) == *"$2"* ]] || fail "missing diagnostic: $2"
    }
    original=$PATH
    root="$HOME/one copy"
    script=$root/activate.sh
    export LD_LIBRARY_PATH=/test/lib PYTHONPATH=/test/python
    export LM_LICENSE_FILE=/test/license CDS_LIC_FILE=""
    alias unrelated="echo ok"
    unchanged() {
        [[ $PWD == "$HOME" && $(<.bashrc) == untouched &&
           $LD_LIBRARY_PATH == /test/lib && $PYTHONPATH == /test/python &&
           $LM_LICENSE_FILE == /test/license && $CDS_LIC_FILE == "" &&
           ${BASH_ALIASES[unrelated]} == "echo ok" ]] || fail "session changed"
    }

    source "./one copy/activate.sh" || fail "activation"
    for tool in rg fd fzf tmux; do
        [[ $(command -v "$tool") == "$root/bin/$tool" ]] || fail "$tool resolution"
    done
    alias dev_ll >/dev/null && declare -F dev_vim >/dev/null &&
        declare -F dev_tmux >/dev/null || fail "config"
    rg --version >/dev/null || fail "rg execution"
    source "$script" || fail "repeat"
    reject "$HOME/two copy/activate.sh" dev_deactivate
    [[ $PATH == "$root/bin:$original" ]] || fail "duplicate or switched PATH"
    unchanged
    dev_deactivate || fail "restore"
    clean
    unchanged

    for tool in rg fd fzf tmux; do
        file=$root/bin/$tool
        chmod -x "$file" || fail chmod
        reject "$script" "$file"
        clean
        chmod +x "$file"
        mv "$file" "$file.saved" || fail save
        reject "$script" "$file"
        clean
        cp /bin/false "$file"
        reject "$script" "$file"
        clean
        mv -f "$file.saved" "$file"
        alias "$tool=echo kept"
        reject "$script" "$tool"
        [[ ${BASH_ALIASES[$tool]} == "echo kept" ]] || fail "alias lost"
        unalias "$tool"
        clean
    done
    fd() { echo kept; }
    reject "$script" fd
    [[ $(fd) == kept ]] || fail "function lost"
    unset -f fd

    # The last version check succeeds but makes rg unavailable after preflight.
    mv "$root/bin/tmux" "$root/bin/saved"
    printf "%s\n" "#!/bin/bash" "chmod -x \"\${0%/*}/rg\"" > "$root/bin/tmux"
    chmod +x "$root/bin/tmux"
    reject "$script" "$root/bin/rg"
    [[ ! -x $root/bin/rg ]] || fail "rollback fixture"
    clean
    unchanged
    mv -f "$root/bin/saved" "$root/bin/tmux"
    chmod +x "$root/bin/rg"

    for cfg in bashrc vimrc tmux.conf; do
        mv "$root/config/$cfg" "$root/config/saved"
        reject "$script" "$root/config/$cfg"
        mv "$root/config/saved" "$root/config/$cfg"
        clean
    done
    cp "$root/config/bashrc" "$root/config/saved"
    echo "return 1" >> "$root/config/bashrc"
    reject "$script" "$root/config/bashrc"
    clean
    unchanged
    mv "$root/config/saved" "$root/config/bashrc"
    alias dev_ll="echo kept"
    reject "$script" dev_ll
    [[ ${BASH_ALIASES[dev_ll]} == "echo kept" ]] || fail "dev_ll overwritten"
    unalias dev_ll
    dev_vim() { echo kept; }
    reject "$script" dev_vim
    [[ $(dev_vim) == kept ]] || fail "dev_vim overwritten"
    unset -f dev_vim

    dev_deactivate() { echo existing; }
    reject "$script" dev_deactivate
    [[ $(dev_deactivate) == existing ]] || fail "function overwritten"
    unset -f dev_deactivate
    alias dev_deactivate="echo kept"
    reject "$script" dev_deactivate
    [[ ${BASH_ALIASES[dev_deactivate]} == "echo kept" ]] || fail "alias overwritten"
    unalias dev_deactivate
    alias rg="echo kept"
    reject "$script" rg
    unalias rg
    clean
    unchanged

    (readonly PATH; reject "$script" PATH; clean) || fail "readonly PATH"
    expected="$root/bin::$PATH:::"
    original=":$root/bin:$PATH:::$root/bin:"
    PATH=$original
    source "$script" || fail "preexisting bin"
    [[ $PATH == "$expected" ]] || fail "preexisting or empty entries"
    PATH="$PATH:/manual"
    dev_deactivate || fail "restore duplicates"
    clean

    PATH=""
    export -n PATH
    source "$script" && dev_deactivate || fail "empty PATH"
    [[ $PATH == "" && $(declare -p PATH) == "declare -- "* ]] || fail "empty PATH changed"
    unset PATH
    source "$script" && dev_deactivate || fail "unset PATH"
    [[ ! ${PATH+x} ]] || fail "PATH still set"
    echo "PASS Bash $BASH_VERSION"
')
[[ $result == "PASS Bash "* ]] || exit 1
printf '%s\n' "$result"
