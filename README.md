# dev-setup

在联网 Linux 或 WSL2 上准备一次，把同一个压缩包带到离线服务器。当前支持 **Linux x86_64**，目标机使用 Bash、Zsh 或 Tcsh 之一，包含 rg 16.0.0、fd 10.5.2、fzf 0.76.0 和 tmux 3.8a。全程无需 sudo。

## 联网端 · 一键准备

在仓库根目录执行，需 Bash、curl、GNU coreutils、tar 和 gzip。

```bash
./prepare.sh --package
```

也可分开执行。单独运行 `./prepare.sh` 从上游下载固定版本，校验 SHA-256，检查四个工具能否启动。已备齐且校验通过时不重复下载。遇到不同版本或软链接会停止，请先备份并移走提示的文件。只在本机使用时，准备好后在项目目录加载下方对应入口即可。

`./package.sh` 可断网运行。它按 `tools.sha256` 清单复核并打包工具和许可证，附带激活脚本、项目配置、清单和本文档。将 `dist/` 下这两个文件一起传入内网：

- `dev-setup-v0.1-linux-x86_64.tar.gz`
- `dev-setup-v0.1-linux-x86_64.tar.gz.sha256`

## 离线端 · 校验、解压、激活

在允许执行程序且没有同名 `dev-setup/` 的目录中校验并解压。无需 Git、curl 或编译器。

```sh
sha256sum -c dev-setup-v0.1-linux-x86_64.tar.gz.sha256 && tar -xzf dev-setup-v0.1-linux-x86_64.tar.gz
```

在当前终端按 Shell 选择一行。以后打开新终端只需重新加载入口。

| Shell | 激活命令 | 检查工具来源 |
| --- | --- | --- |
| Bash、Zsh | `source ./dev-setup/activate.sh` | `type -a rg fd fzf tmux` |
| Tcsh | `source ./dev-setup/activate.csh` | `where rg fd fzf tmux` |

四个命令应优先指向解压目录的 `bin/`。路径含空格时请用双引号，目录名不能含冒号。Tcsh 通过 Linux 的 `/proc/$$/fd` 和 `/usr/bin/readlink` 定位入口，保留文件名 `activate.csh`。请为项目保留 `DEV_SETUP_` 前缀。

- 激活仅在当前会话调整 `PATH` 和添加下列命令。重复激活只需恢复一次，切换副本前先恢复。恢复会覆盖期间手动修改的 `PATH`，不影响已启动的进程。
- 四个工具均为静态构建。tmux 仍需系统能识别当前 `TERM`。
- 激活前检查四个工具的执行权限、版本命令和同名别名或函数。若激活后任一命令未指向项目副本，会恢复原环境并报告路径。

## 会话命令

| 命令 | 作用 |
| --- | --- |
| `dev_ll` | 用 `ls -lhA` 查看文件 |
| `dev_vim 文件` | 用本机 Vim 和项目 vimrc 打开文件，显示行号、启用增量搜索。无需预装 Vim 即可激活 |
| `dev_tmux new -s work` | 在当前 Shell 专用的 tmux 服务器上创建会话，保留 20000 行历史，使用 vi 键位 |
| `dev_deactivate` | 删除项目命令并恢复路径，不关闭 tmux 会话 |

`dev_tmux` 使用 `dev-setup-$$` 作为服务器名，其中 `$$` 是当前 Shell 的进程号。可在原终端用 `dev_tmux attach -t work` 重连。原有 Vim 和 tmux 配置文件保持不变。仅加载可信副本，恢复范围限于项目声明的命令和路径。

## 验证

已在 Debian 13（Bash 5.2、Zsh 5.9、Tcsh 6.24）和断网 CentOS 7.9 容器（Bash 4.2、Zsh 5.0.2、Tcsh 6.18、glibc 2.17）验证。容器共用宿主内核，实际内网服务器和 WSL2 上的完整流程仍需验证。

在准备好的源码目录用 Bash 执行测试，请勿用 `source` 加载测试脚本。

```bash
bash tests/smoke.sh
bash tests/offline.sh
bash tests/shells.sh  # 测试机需同时提供 zsh 和 tcsh
```

开发计划见源码仓库的 `AGENTS.md`。
