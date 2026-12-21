# dev-setup 开发约定

适用于整个仓库。先读 [README.md](README.md) 确认当前用法。v0.1 面向 Ubuntu / AlmaLinux WSL2、联网普通用户服务器和离线 CentOS 7 研发机，均为 Linux x86_64。

## 实现边界

- 使用 UTF-8、LF，兼容 Bash 4.2、glibc 2.17。只允许 `prepare.sh` 联网。打包、激活和恢复均须离线，不依赖 sudo、Python、系统安装步骤或包管理器。
- 优先选上游静态构建。更新版本时同步核对发布地址、下载文件 SHA-256、`tools.sha256`、许可证及 README。先校验后解包或执行。检查 tmux 的 libevent、ncurses 和 terminfo 支持，不修改全局库路径。
- `bin/`、`licenses/` 和 `dist/` 为本地产物，不提交 Git。打包仅收录清单中的普通文件、清单本身、README、激活入口和明确列出的配置。禁止携带凭据、内部主机名和公司专用路径。参考其他项目时独立实现，不复制未经许可的代码。
- 从入口定位根目录，支持含空格路径。不改写已有配置，不向家目录安装软链接，不修改 `LD_LIBRARY_PATH`、`PYTHONPATH`、`LM_LICENSE_FILE`、`CDS_LIC_FILE` 等变量。
- 激活只修改 `PATH` 和明确列出的变量、别名及函数。内部状态使用 `DEV_SETUP_` 前缀。首次激活保存快照，区分未设置和空值。冲突时保留原定义，失败时回滚，恢复时清理临时状态。被 `source` 的入口不得退出调用者的 Shell。

## 分阶段验收

阶段 1–6 已实现，发布前须在三类实际环境复验。

| 阶段 | 功能 | 通过条件 |
| --- | --- | --- |
| 1 | Bash 激活与恢复 | 使用当前阶段的完整副本通过 `tests/smoke.sh` |
| 2 | `prepare.sh` | 干净源码副本中下载四个固定版本及许可证，校验后才写入。四个版本命令成功，重复执行不联网，校验失败不覆盖原文件 |
| 3 | `package.sh` | 断网打包并生成校验文件。缺失、不可执行或被篡改的工具使打包失败，保留旧包。新目录解压后四个工具均来自包内，能实际查询、过滤和启动独立 tmux 会话 |
| 4 | 四工具激活与回滚 | 激活前检查权限、版本和名称冲突。模拟启动失败和中途失败，报告路径或名称并完整恢复 |
| 5 | 个人配置 | Bash 配置可恢复。用 `dev_vim` 的 `-u` 和 `dev_tmux` 的 `-L`、`-f` 隔离新进程和服务器，原会话与配置不变 |
| 6 | Zsh、Tcsh | 分别通过 `activate.sh` 和 `activate.csh` 复验激活、隔离、失败回滚和 `dev_deactivate` |

Bash 与 Zsh 共用入口，分别加载 `config/bashrc` 和 `config/zshrc`。Tcsh 通过 Linux `/proc` 定位 `activate.csh` 并加载 `config/tcshrc`。Shell 配置仅定义 `dev_ll`、`dev_vim`、`dev_tmux`。增删命令时同步修改冲突检查、恢复逻辑及测试。验证配置加载失败的回滚，在临时 HOME 和独立套接字目录中对照默认与项目 tmux 服务器的会话和选项。

## 回归检查

- 在临时 `HOME`、测试副本和独立交互会话中运行 `bash tests/smoke.sh`。从仓库外加载含空格路径的副本，工作目录不变。重复激活不叠加，跨副本激活被拒绝，一次恢复后 `PATH` 逐字一致，无项目残留。
- 逐一移走四个工具、取消执行权限、预设同名函数或别名，并模拟预检后工具失效。须明确报错，Shell 可继续使用，原别名、空变量、EDA 环境和启动文件不变。
- 在干净源码副本执行 `./prepare.sh --package`，再断网运行 `bash tests/offline.sh`。按 README 在新目录校验并解压成品，验证实际命令和终端。不得操作用户已有的 tmux 服务器。
- 用 `bash tests/shells.sh` 复验 Zsh、Tcsh 的交互行为，也可传入解压目录。保留对 CentOS 7 上 Zsh 5.0.2 和 Tcsh 6.18 的兼容性。
- 交付时记录平台、Shell 版本和未测项。语法检查和容器测试不能替代真机验收。实现通过验证后再更新 README 状态。
