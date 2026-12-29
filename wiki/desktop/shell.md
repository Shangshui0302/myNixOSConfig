---
title: Shell 环境
category: desktop
tags: [shell, fish, bash, starship, zellij]
updated: 2026-12-29
---

# Shell 环境指南

本机使用 fish 作为默认 shell，bash 作为备选（带 ble.sh 增强），starship 作为统一提示符。

宿主的 `~/.local/bin` 由 Home Manager 的 `xdg.localBinInPath` 加入会话 PATH，
供 Bash、Fish 和桌面应用共用。Distrobox 内仍优先使用容器的 `$HOME/.local/bin`
和发行版命令目录，只修改当前进程的 PATH，不写共用的 `fish_user_paths`；
详见 [Distrobox 的 Shell 配置](../dev/distrobox.md#shell-与-neovim-配置)。

新的交互式 Bash/Fish 会为 DSH headless 读取已保存的 API key，保留已有环境变量，
具体来源、权限要求和刷新方式见 [DSH 终端凭据](../dev/dsh-x.md#终端凭据)。

## Shell 选择

| Shell | 角色 | 特点 |
|-------|------|------|
| **fish** | 默认 | 语法高亮、自动建议、4 个插件 |
| **bash** | 备选 | ble.sh 语法高亮/补全、脚本兼容 |

终端模拟器：**Foot**，由 Home Manager 的 `home/de/foot.nix` 管理，默认启动 fish。`home/de/hyprland.nix` 另安装 `kitty` 作为 Hyprland 安全模式（`SUPER+Q`）的默认备用终端；ghostty 暂时禁用。

### Foot 透明度与模糊

`home/de/foot.nix` 的 `programs.foot.settings."colors-dark"` 分别控制背景透明度和模糊请求：

| 设置 | 当前值 | 含义 |
| --- | --- | --- |
| `alpha` | `0.55` | 背景 55% 不透明；`1` 完全不透明，`0` 完全透明 |
| `blur` | `yes` | 请求合成器模糊透明背景；实际效果取决于合成器支持 |

要更透明，继续调低 `alpha`；例如 `0.5` 比 `0.55` 更透明。该选项调整终端背景，不改变文字本身的透明度。

Hyprland 还通过 `home/de/hyprland.nix` 给整个窗口叠加 `active_opacity = 0.88`、`inactive_opacity = 0.82`；这些值会连同文字一起影响。背景模糊已启用，强度为 `size = 15`、`passes = 4`，`ignore_opacity = true`。

niri 的 `home/de/niri.nix` 有匹配 Foot 的窗口规则，启用 `background-effect { xray false; blur true; }`。Foot 的透明度配置在两个主桌面会话中共用。

修改 Nix 后手动应用系统配置，再打开新的 Foot 窗口。已有窗口不会因配置文件更新自动重读；使用 `footclient` 时，服务进程也需要重新读取配置，新登录会话会重新启动该服务。当前 Foot 配色和透明度固定在该模块，不随 Matugen / Darkman 切换。

## 别名速查

两个 shell 共享相同别名：

| 别名 | 实际命令 | 说明 |
|------|----------|------|
| `ls` | `eza --icons=auto` | 彩色文件列表 + Nerd 图标 |
| `ll` | `eza -l --icons=auto` | 详细列表 |
| `la` | `eza -a --icons=auto` | 显示隐藏文件 |
| `lla` | `eza -la --icons=auto` | 详细列表并显示隐藏文件 |
| `lt` | `eza -T --icons=auto` | 树形展示 |

`cat`、`grep`、`find`、`top`、`tree` 不再覆盖系统原命令，避免 `grep -iE` 等传统参数被现代工具误解析。需要这些工具时直接运行 `bat`、`rg`、`fd`、`btop`、`eza`；树形查看仍可使用 `lt` 或 `eza -T`。

主 DE 与 NextKDE 的 btop 使用 `matugen` 主题的深色变体。由于 Foot 背景固定为深色，Darkman 切换深浅色时 btop 不切换背景；主 DE 的 `theme-apply` 在色板变化时发送 `SIGUSR2` 让运行中的 btop 重读文件。静态 `blackgolden` 主题仍保留作备用。

## Starship 提示符

格式：`OS NixOS 用户@主机 📁路径 分支 状态 语言模块 时间 电池` + 换行 + `❯`

模块说明：

| 模块 | 显示内容 | 示例 |
|------|----------|------|
| `os` | NixOS Logo (蓝色) | `󱄅` |
| `username` | 用户名 (绿色) | `lishangshui` |
| `hostname` | 主机名 (蓝色) | `MechRevo-NixOS` |
| `directory` | 当前路径 (蓝色) | `📁~/myNixOSConfig` |
| `git_branch` | 分支名 (紫色) | `main` |
| `git_status` | 工作区状态 (黄色) | `+1 !2 ?3` |
| `git_metrics` | 增删行数 | `+10 -3` |
| `nix_shell` | Nix shell 状态 | `󱄅 pure/impure` |
| `python` | Python 版本+虚拟环境 | `󰌠 3.12 (.venv)` |
| `nodejs` | Node.js 版本 | ` 22.0` |
| `rust` | Rust 版本 | `󱘗 1.85` |
| `docker_context` | Docker 上下文 | `󰡨 default` |
| `time` | 当前时间 | `󰥔 14:30` |
| `battery` | 电池电量 | 颜色随电量变化 |
| `cmd_duration` | 命令耗时 | ≥2s 时显示 |
| `character` | 提示符 `❯` | 绿色(成功)/红色(失败) |

## Zellij

终端多路复用器。主 DE 和 NextKDE 使用运行时生成的 `matugen` 主题。主题文件位于
`~/.config/zellij/themes/matugen.kdl`，分别由主 DE 的 Darkman 分发链或 NextKDE 的 `kos-colors` 按当前模式更新；Zellij 会监视主题文件，已存在的会话通常无需重启即可刷新。

```bash
zellij           # 启动
zellij attach    # 重新连接已有会话
```

常用快捷键见 Zellij 内置帮助 (`Ctrl+g` → `?`)。

主 DE 如果主题没有刷新，先确认当前文件和 Darkman 状态；NextKDE 请检查 `kos-colors.path`：

```bash
darkman get
zellij setup --check
stat ~/.config/zellij/themes/matugen.kdl
```

## Ghostty 保留快捷键

大部分默认绑定已解除（让 Hyprland 管理），仅保留以下：

| 快捷键 | 功能 |
|--------|------|
| `Ctrl+Shift+C` | 复制到剪贴板 |
| `Ctrl+Shift+V` | 从剪贴板粘贴 |
| `Ctrl+Shift+F` | 搜索 |
| `Ctrl+Shift+I` | 打开检查器 |
| `Ctrl+Shift+P` | 命令面板 |
| `Ctrl++` | 放大字号 |
| `Ctrl+-` | 缩小字号 |
| `Ctrl+0` | 重置字号 |
| `Ctrl+Shift+PageUp` | 跳到上一条提示符 |
| `Ctrl+Shift+PageDown` | 跳到下一条提示符 |

Ghostty 配置：`Catppuccin Mocha` 深色主题，字号 14，滚动限制 10000 行。

## Fish 插件

| 插件 | 功能 |
|------|------|
| `autopair` | 自动补全括号、引号 |
| `done` | 长时间命令完成后发送通知 |
| `grc` | 给 `ping`/`traceroute`/`df` 等输出上色 |
| `colored-man-pages` | man 手册语法高亮 |

## Fish 命令补全

系统层启用 `programs.fish`，让 NixOS 生成系统包的 vendor/manpage 补全；用户层再把需要固定路径的补全显式安装到 `~/.config/fish/completions/`，不依赖固化 profile 是否暴露 `vendor_completions.d`。

- `noctalia`：主命令静态补全，`msg` 子命令从当前 CLI 帮助动态读取
- `darkman`：使用包自带的 Fish 补全
- `nix`、`nixos-rebuild`、`nh`、`codex`、`eza`、`hyprpm`、`niri`、`nixos-firewall-tool`、`podman-remote`、`rclone`、`starship`、`tree-sitter`、`wl-copy`、`wl-paste`、`ya`：直接链接包内 Fish 补全，与 Bash 补全保持同源
- `lxc-*`、旧 `nix-*`、`nixos-container`、`npm`、`sops`、`fdformat`、`newgrp`、`pg`、`raw`、`tunelp`、`storagectl`、`systemd-*`、`virsh`、`virt-admin`、`swapoff`：在 `fish/conf.d/bash-missing-completions.fish` 手写或调用 CLI 的动态补全，覆盖 Bash 对照清单中没有包内 Fish 文件的命令
- `systemd`、`libvirt`、`lxc` 等系统包同时由 NixOS 的 Fish completion generator 从 manpage 生成补全；conf.d 中的手写项用于保持 Bash 清单中的旧命令和动态参数
- `hyprctl`：根据当前 Hyprland 的 `hyprctl --help` 生成命令列表，避免上游生成文件的错位描述
- `hyprland`、`podman`、`howdy`、`shell-switcher`：同样放在用户补全目录

排查补全是否已加载：

```bash
ls ~/.config/fish/completions
fish -c 'complete -C "noctalia msg "'
fish -c 'complete -C "darkman "'
fish -c 'complete -C "nix "'
fish -c 'complete -C "nixos-rebuild "'
fish -c 'complete -C "nh os "'
fish -c 'complete -C "lxc-start --"'
fish -c 'complete -C "nix-build --"'
fish -c 'complete -C "virsh "'
fish -c 'complete -C "hyprctl "'
```

如果目录中的文件已更新但当前终端仍无补全，重新打开 Fish；配置修改需要手动执行 `sudo nixos-rebuild switch --flake .`。

## Bash ble.sh 配置

- 语法高亮：内置命令绿色 (`#abe15b`)、可执行文件蓝色 (`#33adff`)、变量黄色 (`#ffd242`)
- `zoxide` 智能跳转（`z <关键词>`）
- 共享 fish 的所有别名

## Foot 桌面通知

fish 和 bash 均已配置：当命令执行超过 10 秒时，完成后自动弹出桌面通知。

通知通过 foot 的 OSC 777 序列触发，`foot-notify` 脚本调用 `notify-send` 显示通知，点击可聚焦 foot 窗口。

## 环境变量

系统 secrets 通过 sops-nix + age 加密管理（`host/secrets/secrets.yaml`），rebuild 时解密到 `/run/secrets/`。

**用户命令目录**：`~/.local/bin` 和 `~/.config/DSH/bin` 由 Home Manager 加入会话 PATH，
分别承载用户脚本／Distrobox 导出命令与 DSH 命令入口。应用配置后重新登录，
让桌面启动器及其子进程继承新环境；只打开新终端不会更新已运行的桌面应用。

## 常用工作流

```bash
# 快速导航
z myNixOSConfig    # 跳转到配置目录
z Projects         # 跳转到项目目录

# 文件操作
la                 # 查看所有文件
lt                 # 树形查看目录结构
bat README.md      # 高亮预览文件

# 搜索
rg "search term"   # 全文搜索
fd "*.nix"         # 按文件名查找

# 解压
ouch x file.zip    # 通用解压
```

## 相关链接

- [Hyprland](hyprland.md) — `Super + Q` 启动 foot 终端
- [Noctalia](noctalia.md) — 应用启动器默认终端命令 foot
- [NixOS /etc/static 补全约束](../../memory/cards/nixos-etc-static-fish-completion.md) — Fish 补全显式安装到用户目录
- [wiki 首页](../README.md)
