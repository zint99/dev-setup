#!/usr/bin/env bash
# Test both interactive shells against an unpacked bundle or a prepared checkout.
if [[ ${BASH_SOURCE[0]} != "$0" ]]; then
    printf '%s\n' '请使用 bash tests/shells.sh 运行测试。' >&2
    return 1
fi
set -euo pipefail
unset CDPATH TMUX
project=${1:-$(dirname -- "${BASH_SOURCE[0]}")/..}
temp=$(mktemp -d)
trap 'rm -rf -- "$temp"' EXIT
export HOME=$temp TMUX_TMPDIR=$temp HISTFILE=/dev/null
for copy in "$temp/one copy" "$temp/two copy"; do
    mkdir -p "$copy/bin"
    cp "$project"/activate.{sh,csh} "$copy/"
    cp -R "$project/config" "$copy/"
    cp "$project"/bin/{rg,fd,fzf,tmux} "$copy/bin/"
done
cd "$temp"
export LM_LICENSE_FILE=/test/license CDS_LIC_FILE="" LD_LIBRARY_PATH=/test/lib PYTHONPATH=/test/python
printf '%s\n' 'set nonumber' > .vimrc
printf '%s\n' 'set -g history-limit 3333' > .tmux.conf
export TEST_VIM=0
if command -v vim >/dev/null; then export TEST_VIM=1; fi

cat > check.zsh <<'ZSH'
setopt nounset
fail() { print -u2 "FAIL Zsh: $*"; exit 1; }
root="$HOME/one copy"
original=$PATH
alias unrelated='echo kept'
clean() {
    [[ $PATH == "$original" && $PWD == "$HOME" && $LM_LICENSE_FILE == /test/license &&
       $CDS_LIC_FILE == "" && $LD_LIBRARY_PATH == /test/lib && $PYTHONPATH == /test/python &&
       $aliases[unrelated] == 'echo kept' ]] || fail environment
    (( ! ${+DEV_SETUP_STATE} && ! ${+functions[DEV_SETUP_activate]} && ! ${+aliases[dev_ll]} )) || fail state
    for name in dev_deactivate dev_tmux dev_vim; do
        (( ! ${+functions[$name]} )) || fail "$name"
    done
}
reject() {
    if source "$root/activate.sh" 2>error; then fail "accepted $1"; fi
    [[ $(<error) == *"$1"* ]] || fail "diagnostic $1"
    clean
}
source "./one copy/activate.sh" || fail activate
source "$root/activate.sh" || fail repeat
if source "./two copy/activate.sh" 2>error; then fail switch; fi
[[ $PATH == "$root/bin:$original" && $PWD == "$HOME" ]] || fail PATH
for tool in rg fd fzf tmux; do
    [[ $(command -v "$tool") == "$root/bin/$tool" ]] || fail "$tool"
done
alias dev_ll >/dev/null || fail dev_ll
if (( TEST_VIM )); then
    dev_vim -n -es -c 'if !&number || !&smartcase | cquit | endif' -c 'qa!' || fail vim
fi
dev_tmux new-session -d -s smoke 'sleep 20' || fail tmux
[[ $(dev_tmux show-options -gv history-limit) == 20000 ]] || fail config
dev_tmux kill-server || fail server
dev_deactivate || fail deactivate
clean
alias fd='echo kept'
reject fd
unalias fd
dev_tmux() { echo kept; }
if source "$root/activate.sh" 2>error; then fail conflict; fi
[[ $(dev_tmux) == kept ]] || fail overwritten
unfunction dev_tmux
chmod -x "$root/bin/fzf"
reject "$root/bin/fzf"
chmod +x "$root/bin/fzf"
echo 'return 1' >> "$root/config/zshrc"
reject "$root/config/zshrc"
print "PASS Zsh $ZSH_VERSION"
ZSH
zsh -fic 'source ./check.zsh' | tee zsh.log
grep -q 'PASS Zsh' zsh.log

cat > check.csh <<'CSH'
set root = "$HOME/one copy"
setenv PATH ":${PATH}::"
set original = "$PATH"
alias unrelated 'echo kept'
source "./one copy/activate.csh"
if ( $status != 0 ) exit 11
source "$root/activate.csh"
if ( $status != 0 ) exit 12
if ( "$path[1]" != "$root/bin" || "$path[2]" == "$root/bin" ) exit 29
source "./two copy/activate.csh" >& error
if ( $status == 0 ) exit 13
if ( "$path[1]" != "$root/bin" || "$cwd" != "$HOME" ) exit 14
foreach tool ( rg fd fzf tmux )
    if ( "`which $tool`" != "$root/bin/$tool" ) exit 15
end
if ( "`alias dev_ll`" == "" ) exit 16
if ( $TEST_VIM ) then
    dev_vim -n -es -c 'if \!&number || \!&smartcase | cquit | endif' -c 'qa!'
    if ( $status != 0 ) exit 17
endif
dev_tmux new-session -d -s smoke 'sleep 20'
if ( $status != 0 ) exit 18
if ( "`dev_tmux show-options -gv history-limit`" != "20000" ) exit 19
dev_tmux kill-server
dev_deactivate
if ( "$PATH" != "$original" || $?DEV_SETUP_ROOT ) exit 20
alias dev_tmux 'echo kept'
source "$root/activate.csh" >& error
if ( $status == 0 || "`alias dev_tmux`" != "echo kept" ) exit 28
unalias dev_tmux
alias fd 'echo kept'
source "$root/activate.csh" >& error
if ( $status == 0 || "`alias fd`" != "echo kept" ) exit 21
unalias fd
chmod -x "$root/bin/tmux"
source "$root/activate.csh" >& error
if ( $status == 0 || "$PATH" != "$original" ) exit 22
chmod +x "$root/bin/tmux"
echo '/bin/false' >> "$root/config/tcshrc"
source "$root/activate.csh" >& error
if ( $status == 0 || "$PATH" != "$original" || $?DEV_SETUP_ROOT ) exit 23
foreach name ( dev_deactivate dev_ll dev_vim dev_tmux )
    if ( "`alias $name`" != "" ) exit 24
end
if ( "$LD_LIBRARY_PATH" != /test/lib || "$PYTHONPATH" != /test/python ) exit 25
if ( "$LM_LICENSE_FILE" != /test/license || "$CDS_LIC_FILE" != "" ) exit 26
if ( "`alias unrelated`" != "echo kept" || "$cwd" != "$HOME" ) exit 27
if ( $?DEV_SETUP_saved || $?DEV_SETUP_path || $?DEV_SETUP_had || $?DEV_SETUP_result ) exit 30
echo "PASS Tcsh $tcsh"
CSH
printf 'source ./check.csh\nexit\n' | tcsh -fi > tcsh.log
grep 'PASS Tcsh' tcsh.log
grep -qx 'set nonumber' .vimrc
grep -qx 'set -g history-limit 3333' .tmux.conf
