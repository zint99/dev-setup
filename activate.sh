# Load with: source /path/to/dev-setup/activate.sh
if [ -z "${BASH_VERSION-}" ]; then
    printf '%s\n' 'dev-setup: 当前仅支持 Bash。' >&2
    return 1
fi
if ! (return 0 2>/dev/null); then
    printf '%s\n' 'dev-setup: 请在当前 Bash 中使用 source 加载 activate.sh。' >&2
    exit 1
fi

if declare -F DEV_SETUP_activate >/dev/null || alias DEV_SETUP_activate &>/dev/null; then
    printf '%s\n' 'dev-setup: DEV_SETUP_activate 名称冲突。' >&2
    return 1
fi

# Keep scratch variables local and remove the helper even on an early return.
function DEV_SETUP_activate {
    unset -f DEV_SETUP_activate
    local DEV_SETUP_dir DEV_SETUP_root DEV_SETUP_bin DEV_SETUP_attrs
    local DEV_SETUP_rest DEV_SETUP_entry DEV_SETUP_new_path
    DEV_SETUP_dir=${BASH_SOURCE[0]%/*}
    [[ $DEV_SETUP_dir != "${BASH_SOURCE[0]}" ]] || DEV_SETUP_dir=.
    DEV_SETUP_root=$(CDPATH= builtin cd -P -- "${DEV_SETUP_dir:-/}" && builtin pwd -P) || return 1
    if [[ $DEV_SETUP_root == *:* ]]; then
        printf 'dev-setup: PATH 无法表示含冒号的目录 %s\n' "$DEV_SETUP_root" >&2
        return 1
    fi
    DEV_SETUP_bin=$DEV_SETUP_root/bin

    if declare -p DEV_SETUP_STATE &>/dev/null; then
        if ! declare -F dev_deactivate >/dev/null; then
            printf '%s\n' 'dev-setup: DEV_SETUP_STATE 名称冲突。' >&2
            return 1
        fi
        [[ ${DEV_SETUP_STATE[0]-} != "$DEV_SETUP_root" ]] || return 0
        printf '%s\n' 'dev-setup: 请先用 dev_deactivate 恢复已激活的副本。' >&2
        return 1
    fi
    if type dev_deactivate &>/dev/null || alias dev_deactivate &>/dev/null; then
        printf '%s\n' 'dev-setup: dev_deactivate 名称冲突。' >&2
        return 1
    fi
    if alias rg &>/dev/null || declare -F rg >/dev/null; then
        printf '%s\n' 'dev-setup: 已有 rg 别名或函数。' >&2
        return 1
    fi
    if [[ ! -f $DEV_SETUP_bin/rg || ! -x $DEV_SETUP_bin/rg ]] || ! "$DEV_SETUP_bin/rg" --version >/dev/null; then
        printf 'dev-setup: 工具不存在或无法执行 %s/rg\n' "$DEV_SETUP_bin" >&2
        return 1
    fi

    DEV_SETUP_attrs=$(declare -p PATH 2>/dev/null) || DEV_SETUP_attrs=
    case $DEV_SETUP_attrs in
        ''|'declare -- PATH='*) DEV_SETUP_attrs=unexported ;;
        'declare -x PATH='*) DEV_SETUP_attrs=exported ;;
        *) printf '%s\n' 'dev-setup: PATH 只读或带有不支持的属性。' >&2; return 1 ;;
    esac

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
    export PATH="$DEV_SETUP_new_path"

    function dev_deactivate {
        if [[ ${DEV_SETUP_STATE[1]} == x ]]; then
            PATH=${DEV_SETUP_STATE[2]}
            if [[ ${DEV_SETUP_STATE[3]} == exported ]]; then
                export PATH
            else
                export -n PATH
            fi
        else
            unset PATH
        fi
        unset -v DEV_SETUP_STATE
        unset -f dev_deactivate
    }
}
DEV_SETUP_activate
