# dev-setup

一套可以随目录搬走的 Linux 命令行开发环境。复制目录后，在当前终端临时加载个人工具和配置，用完即可恢复。

> **v0.1 设计稿** · 当前仅有文档。以下命令是计划用法，脚本、配置和工具尚未随附。

## v0.1 范围与兼容性

- 面向 Linux x86_64，覆盖 Ubuntu / AlmaLinux WSL2、无 sudo 的联网开发服务器和无 sudo 的离线 CentOS 7 研发机。
- 目标机需有 Bash、Zsh 或 Tcsh 之一。Bash 脚本须兼容 4.2，工具须能在 CentOS 7（glibc 2.17）上运行。
- 激活和恢复均可离线完成，无需 sudo、Python 或包管理器。首版不自动下载安装工具，不管理多套机器配置或插件。

在联网机器上手动备齐工具，保留执行权限，将整个目录复制到目标机。先确认四个工具均能启动，尤其要检查 tmux 的运行库和终端支持。

| 位置 | 用途 |
| --- | --- |
| `bin/` | 随部署目录携带的 `rg`、`fd`、`fzf`、`tmux`，二进制文件不提交 Git |
| `config/` | Bash、Zsh、Tcsh、Vim 和 tmux 的配置 |
| `activate.sh`、`activate.csh` | 按当前 Shell 选择的激活入口 |

## 激活与恢复

假设目录位于 `~/dev-setup`，在当前终端选择一条命令。

| Shell | 激活命令 | 检查工具来源 |
| --- | --- | --- |
| Bash、Zsh | `source ~/dev-setup/activate.sh` | `command -v rg` |
| Tcsh | `source ~/dev-setup/activate.csh` | `which rg` |

激活后，当前 Shell 加载对应配置，项目的 `bin/` 位于 `PATH` 首位，检查结果应指向其中的 `rg`。项目不改写已有配置文件、EDA 库路径或许可证变量。

- `dev_vim` 使用项目配置启动新的 Vim 进程，需本机已有 Vim。
- `dev_tmux` 使用项目配置启动或连接独立的 tmux 服务器。
- `dev_deactivate` 在当前终端恢复环境。同一副本重复激活只需恢复一次。激活另一副本前须先恢复，激活失败时保留原会话。

恢复以首次激活前的 `PATH` 和项目明确管理的 Shell 设置为准，期间对这些项的手动改动会被覆盖。恢复不会关闭 tmux 会话，也不会改变已启动进程继承的环境。

首个里程碑只验证 Bash 和 `rg`。完整计划与验收标准见 [AGENTS.md](AGENTS.md)。
