# Load with: source /path/to/dev-setup/activate.sh
if [ -n "${ZSH_VERSION-}" ]; then
    if [[ $ZSH_EVAL_CONTEXT != *:file ]]; then
        printf '%s\n' 'dev-setup: 请在当前 Zsh 中使用 source 加载 activate.sh。' >&2
        return 1
    fi
elif [ -z "${BASH_VERSION-}" ]; then
    printf '%s\n' 'dev-setup: 请在 Bash 或 Zsh 中使用 source 加载 activate.sh。' >&2
    return 1
elif ! (return 0 2>/dev/null); then
    printf '%s\n' 'dev-setup: 请在当前 Bash 中使用 source 加载 activate.sh。' >&2
    exit 1
fi

if typeset -f DEV_SETUP_activate >/dev/null || alias DEV_SETUP_activate &>/dev/null; then
    printf '%s\n' 'dev-setup: DEV_SETUP_activate 名称冲突。' >&2
    return 1
fi

# Keep scratch variables local and remove the helper even on an early return.
function DEV_SETUP_activate {
    unset -f DEV_SETUP_activate
    local DEV_SETUP_dir DEV_SETUP_root DEV_SETUP_bin DEV_SETUP_attrs
    local DEV_SETUP_rest DEV_SETUP_entry DEV_SETUP_new_path
    local DEV_SETUP_source DEV_SETUP_rc
    if [[ -n ${ZSH_VERSION-} ]]; then
        emulate -L zsh
        setopt KSH_ARRAYS
        DEV_SETUP_source=${(%):-%x}
        DEV_SETUP_rc=zshrc
    else
        DEV_SETUP_source=${BASH_SOURCE[0]}
        DEV_SETUP_rc=bashrc
    fi
    DEV_SETUP_dir=${DEV_SETUP_source%/*}
    [[ $DEV_SETUP_dir != "$DEV_SETUP_source" ]] || DEV_SETUP_dir=.
    DEV_SETUP_root=$(CDPATH= builtin cd -P -- "${DEV_SETUP_dir:-/}" && builtin pwd -P) || return 1
    if [[ $DEV_SETUP_root == *:* ]]; then
        printf 'dev-setup: PATH 无法表示含冒号的目录 %s\n' "$DEV_SETUP_root" >&2
        return 1
    fi
    DEV_SETUP_bin=$DEV_SETUP_root/bin

    if typeset -p DEV_SETUP_STATE &>/dev/null; then
        if ! typeset -f dev_deactivate >/dev/null; then
            printf '%s\n' 'dev-setup: DEV_SETUP_STATE 名称冲突。' >&2
            return 1
        fi
        [[ ${DEV_SETUP_STATE[0]-} != "$DEV_SETUP_root" ]] || return 0
        printf '%s\n' 'dev-setup: 请先用 dev_deactivate 恢复已激活的副本。' >&2
        return 1
    fi
    local DEV_SETUP_tool DEV_SETUP_flag DEV_SETUP_file
    for DEV_SETUP_tool in dev_deactivate dev_ll dev_vim dev_tmux; do
        if type "$DEV_SETUP_tool" &>/dev/null || alias "$DEV_SETUP_tool" &>/dev/null; then
            printf 'dev-setup: %s 名称冲突。\n' "$DEV_SETUP_tool" >&2
            return 1
        fi
    done
    for DEV_SETUP_file in "$DEV_SETUP_root/config/$DEV_SETUP_rc" "$DEV_SETUP_root"/config/{vimrc,tmux.conf}; do
        if [[ ! -f $DEV_SETUP_file || ! -r $DEV_SETUP_file ]]; then
            printf 'dev-setup: 配置缺失或不可读 %s\n' "$DEV_SETUP_file" >&2
            return 1
        fi
    done
    for DEV_SETUP_tool in rg fd fzf tmux; do
        if alias "$DEV_SETUP_tool" &>/dev/null || typeset -f "$DEV_SETUP_tool" >/dev/null; then
            printf 'dev-setup: 已有 %s 别名或函数。\n' "$DEV_SETUP_tool" >&2
            return 1
        fi
        DEV_SETUP_file=$DEV_SETUP_bin/$DEV_SETUP_tool
        if [[ ! -f $DEV_SETUP_file || ! -x $DEV_SETUP_file ]]; then
            printf 'dev-setup: 工具缺失或不可执行 %s\n' "$DEV_SETUP_file" >&2
            return 1
        fi
        DEV_SETUP_flag=--version
        [[ $DEV_SETUP_tool != tmux ]] || DEV_SETUP_flag=-V
        if ! "$DEV_SETUP_file" "$DEV_SETUP_flag" >/dev/null; then
            printf 'dev-setup: 启动失败 %s %s\n' "$DEV_SETUP_file" "$DEV_SETUP_flag" >&2
            return 1
        fi
    done

    if [[ -n ${ZSH_VERSION-} ]]; then
        case ${parameters[PATH]-} in
            *readonly*) printf '%s\n' 'dev-setup: PATH 只读。' >&2; return 1 ;;
            *export*) DEV_SETUP_attrs=exported ;;
            *) DEV_SETUP_attrs=unexported ;;
        esac
    else
        DEV_SETUP_attrs=$(declare -p PATH 2>/dev/null) || DEV_SETUP_attrs=
        case $DEV_SETUP_attrs in
            ''|'declare -- PATH='*) DEV_SETUP_attrs=unexported ;;
            'declare -x PATH='*) DEV_SETUP_attrs=exported ;;
            *) printf '%s\n' 'dev-setup: PATH 只读或带有不支持的属性。' >&2; return 1 ;;
        esac
    fi

    # Move an existing bin entry to the front without changing other entries.
    DEV_SETUP_new_path=$DEV_SETUP_bin
    DEV_SETUP_rest=${PATH:+$PATH:}
    while [[ -n $DEV_SETUP_rest ]]; do
        DEV_SETUP_entry=${DEV_SETUP_rest%%:*}
        DEV_SETUP_rest=${DEV_SETUP_rest#*:}
        [[ $DEV_SETUP_entry == "$DEV_SETUP_bin" ]] || DEV_SETUP_new_path+=:$DEV_SETUP_entry
    done

    # Snapshot: project root, PATH presence, original value, export status.
    DEV_SETUP_STATE=("$DEV_SETUP_root" "${PATH+x}" "${PATH-}" "$DEV_SETUP_attrs")

    function dev_deactivate {
        if [[ -n ${ZSH_VERSION-} ]]; then
            emulate -L zsh
            setopt KSH_ARRAYS
        fi
        if [[ ${DEV_SETUP_STATE[1]} == x ]]; then
            PATH=${DEV_SETUP_STATE[2]}
            if [[ ${DEV_SETUP_STATE[3]} == exported ]]; then
                export PATH
            elif [[ -n ${ZSH_VERSION-} ]]; then
                typeset -g +x PATH
            else
                export -n PATH
            fi
        else
            unset PATH
        fi
        unalias dev_ll 2>/dev/null || :
        unset -f dev_vim dev_tmux 2>/dev/null || :
        unset -v DEV_SETUP_STATE
        unset -f dev_deactivate
    }
    export PATH="$DEV_SETUP_new_path"
    if ! source "$DEV_SETUP_root/config/$DEV_SETUP_rc" ||
       ! alias dev_ll &>/dev/null || ! typeset -f dev_vim >/dev/null || ! typeset -f dev_tmux >/dev/null; then
        printf 'dev-setup: 加载失败 %s/config/%s，正在恢复环境。\n' "$DEV_SETUP_root" "$DEV_SETUP_rc" >&2
        dev_deactivate
        return 1
    fi
    # A tool can disappear or be shadowed between preflight and activation.
    for DEV_SETUP_tool in rg fd fzf tmux; do
        DEV_SETUP_file=$DEV_SETUP_bin/$DEV_SETUP_tool
        if [[ ! -x $DEV_SETUP_file || $(builtin command -v "$DEV_SETUP_tool") != "$DEV_SETUP_file" ]]; then
            printf 'dev-setup: 无法解析到 %s，正在恢复环境。\n' "$DEV_SETUP_file" >&2
            dev_deactivate
            return 1
        fi
    done
}
DEV_SETUP_activate
