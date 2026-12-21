# dev-setup

一套可以随目录搬走的 Linux 命令行开发环境。目标是在个人 WSL、能联网的普通用户服务器和离线研发机上，用同一条命令临时加载常用工具和配置。

> **v0.1 设计稿** · 当前仅有文档。下文约定首版用法，激活脚本、配置和工具尚未随附。

## 准备目录

首版面向 Linux x86_64。目标机器需有 Bash、Zsh 或 Tcsh。提前在可联网的机器上备好工具，保留执行权限，将整个目录复制到目标机器。激活过程不需要网络或 sudo。

| 位置 | 内容 |
| --- | --- |
| `bin/` | 手动准备的 `tmux`、`rg`、`fd`、`fzf`，需能在目标系统运行 |
| `config/` | Bash、Zsh、Tcsh、Vim 和 tmux 的配置 |
| `activate.sh` | Bash 和 Zsh 的入口 |
| `activate.csh` | Tcsh 的入口 |

## 使用示例

假设目录位于 `~/dev-setup`，在当前终端按所用 Shell 选择一条命令。

**Bash 或 Zsh**

```sh
source ~/dev-setup/activate.sh
```

**Tcsh**

```tcsh
source ~/dev-setup/activate.csh
```

激活后，用 `which rg` 确认命令来自项目的 `bin/`。例如，在回归结果目录中查找日志里的时序指标。

```sh
rg -n -g '*.log' 'WNS|TNS' .
```

用完后在同一终端执行以下命令，恢复激活前的命令搜索路径和项目改动过的 Shell 设置。

```sh
dev_deactivate
```

重复激活只需恢复一次。恢复操作不会关闭正在运行的 tmux 会话，也不会撤回已启动进程继承的环境。

## 使用边界

- 保留已有的 Shell 启动文件、Vim 和 tmux 配置，不改动 EDA 工具的库路径和授权设置。
- 激活时会临时调整当前 Shell 的 `PATH`。需要原有工具版本时，先恢复环境或另开一个未激活的终端。
- 首版手动准备工具，不自动下载、安装系统软件或按机器维护多套配置。

开发和验收约定见 [AGENTS.md](AGENTS.md)。
