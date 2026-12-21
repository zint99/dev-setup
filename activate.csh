# Tcsh on Linux: source /path/to/dev-setup/activate.csh
# $0 names the shell. Find the open source file without assuming a fixed fd.
set DEV_SETUP_result = 1
set DEV_SETUP_dir = ""
foreach DEV_SETUP_file ( "`/usr/bin/readlink /proc/$$/fd/*`" )
    if ( "$DEV_SETUP_file:t" == "activate.csh" ) then
        set DEV_SETUP_dir = "$DEV_SETUP_file:h"
        break
    endif
end
if ( "$DEV_SETUP_dir" == "" || "$DEV_SETUP_dir" =~ *:* ) then
    echo "dev-setup: 无法定位 activate.csh，请检查 /proc 和目录名。" >& /dev/stderr
    goto DEV_SETUP_done
endif
if ( $?DEV_SETUP_ROOT ) then
    if ( "$DEV_SETUP_ROOT" == "$DEV_SETUP_dir" && "`alias dev_deactivate`" != "" ) then
        set DEV_SETUP_result = 0
    else
        echo "dev-setup: DEV_SETUP_ROOT 冲突或已有其他副本，请先 dev_deactivate。" >& /dev/stderr
    endif
    goto DEV_SETUP_done
endif
if ( ! $?path ) then
    echo "dev-setup: Tcsh 的 path 数组不存在。" >& /dev/stderr
    goto DEV_SETUP_done
endif
if ( $?DEV_SETUP_saved || $?DEV_SETUP_path || $?DEV_SETUP_had ) then
    echo "dev-setup: DEV_SETUP_ 状态变量冲突。" >& /dev/stderr
    goto DEV_SETUP_done
endif
foreach DEV_SETUP_name ( dev_deactivate dev_ll dev_vim dev_tmux )
    # Quoting the name makes Tcsh ignore aliases in the where builtin.
    where $DEV_SETUP_name >& /dev/null
    if ( $status == 0 ) goto DEV_SETUP_conflict
end
foreach DEV_SETUP_name ( tcshrc vimrc tmux.conf )
    set DEV_SETUP_file = "$DEV_SETUP_dir/config/$DEV_SETUP_name"
    if ( ! -f "$DEV_SETUP_file" || ! -r "$DEV_SETUP_file" ) then
        echo "dev-setup: 配置缺失或不可读 $DEV_SETUP_file" >& /dev/stderr
        goto DEV_SETUP_done
    endif
end
foreach DEV_SETUP_name ( rg fd fzf tmux )
    if ( "`alias $DEV_SETUP_name`" != "" ) goto DEV_SETUP_conflict
    set DEV_SETUP_file = "$DEV_SETUP_dir/bin/$DEV_SETUP_name"
    if ( ! -f "$DEV_SETUP_file" || ! -x "$DEV_SETUP_file" ) then
        echo "dev-setup: 工具缺失或不可执行 $DEV_SETUP_file" >& /dev/stderr
        goto DEV_SETUP_done
    endif
    set DEV_SETUP_flag = --version
    if ( "$DEV_SETUP_name" == tmux ) set DEV_SETUP_flag = -V
    "$DEV_SETUP_file" "$DEV_SETUP_flag" > /dev/null
    if ( $status != 0 ) then
        echo "dev-setup: 启动失败 $DEV_SETUP_file $DEV_SETUP_flag" >& /dev/stderr
        goto DEV_SETUP_done
    endif
end

# Tcsh keeps its path array even when the environment lacks PATH.
set DEV_SETUP_ROOT = "$DEV_SETUP_dir"
set DEV_SETUP_had = $?PATH
set DEV_SETUP_saved = ""
if ( $?PATH ) then
    set DEV_SETUP_saved = "$PATH"
endif
set DEV_SETUP_path = ( $path:q )
set DEV_SETUP_new = ( "$DEV_SETUP_ROOT/bin" )
foreach DEV_SETUP_entry ( $path:q )
    if ( "$DEV_SETUP_entry" != "$DEV_SETUP_ROOT/bin" ) set DEV_SETUP_new = ( $DEV_SETUP_new:q "$DEV_SETUP_entry" )
end
alias dev_deactivate 'unalias dev_ll dev_vim dev_tmux; set path = ( $DEV_SETUP_path:q ); if ( $DEV_SETUP_had ) setenv PATH "$DEV_SETUP_saved"; if ( $DEV_SETUP_had == 0 ) unsetenv PATH; unset DEV_SETUP_had DEV_SETUP_path DEV_SETUP_saved DEV_SETUP_ROOT; unalias dev_deactivate'
set path = ( $DEV_SETUP_new:q )
rehash
source "$DEV_SETUP_ROOT/config/tcshrc"
if ( $status != 0 ) goto DEV_SETUP_config_error
foreach DEV_SETUP_name ( dev_ll dev_vim dev_tmux )
    if ( "`alias $DEV_SETUP_name`" == "" ) goto DEV_SETUP_config_error
end
foreach DEV_SETUP_name ( rg fd fzf tmux )
    set DEV_SETUP_file = "$DEV_SETUP_ROOT/bin/$DEV_SETUP_name"
    if ( ! -x "$DEV_SETUP_file" || "`which $DEV_SETUP_name`" != "$DEV_SETUP_file" ) then
        echo "dev-setup: 无法解析到 $DEV_SETUP_file，正在恢复环境。" >& /dev/stderr
        dev_deactivate
        goto DEV_SETUP_done
    endif
end
set DEV_SETUP_result = 0
goto DEV_SETUP_done

DEV_SETUP_config_error:
echo "dev-setup: 加载失败 $DEV_SETUP_ROOT/config/tcshrc，正在恢复环境。" >& /dev/stderr
dev_deactivate
goto DEV_SETUP_done

DEV_SETUP_conflict:
echo "dev-setup: $DEV_SETUP_name 名称冲突。" >& /dev/stderr

DEV_SETUP_done:
unset DEV_SETUP_dir DEV_SETUP_file DEV_SETUP_name DEV_SETUP_flag DEV_SETUP_new DEV_SETUP_entry
# Only the numeric result is interpolated. Keep source's return status.
eval "unset DEV_SETUP_result; set status=$DEV_SETUP_result"
