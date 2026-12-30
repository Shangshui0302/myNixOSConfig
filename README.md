# myNixOSConfig

MechRevo-NixOS 的 NixOS flakes + Home Manager 配置。

两个桌面变体复用通用应用与字体，桌面服务和配色入口分别管理；共用用户目录中的可写状态仍可能跨变体保留。字体仅在源内容变化时同步，NextKDE 的 Shell 仅在包版本变化或需要修复时重新部署。

Chrome 与网易云网页版固定使用共享 KWallet 保存加密存储密钥；保留人脸登录，新会话首次使用钱包时手动解锁，详见 [KWallet](wiki/desktop/keyring.md)。

SSH 使用登录时启动的 OpenSSH agent，首次解锁后在代理运行期间复用密钥；见 [SSH 私钥解锁](wiki/desktop/keyring.md#ssh-私钥解锁)。

[DSH-X](wiki/dev/dsh-x.md) 的桌面外壳使用 Electron，DSH 核心固定使用 Nix 提供的 Node 24（含 npm/npx），以避开 Linux 上 Electron 与 sharp 的 GLib 冲突。
其命令入口目录 `~/.config/DSH/bin` 与用户命令目录 `~/.local/bin` 由 Home Manager 加入会话 PATH；
Noctalia 启动器保留该 PATH，供桌面应用继承。路径修改需应用配置并重新登录。
登录自启和核心更新重启使用 Nix 启动入口，诊断卸载助手跟随专用 Node；适配不兼容时保留核心并明确报错。

## 当前系统

| 项目 | 配置 |
| --- | --- |
| 系统 | NixOS 26.11，主 `nixpkgs` 固定提交；`latest` 供单包取新，26.05 仅作备用来源 |
| 主桌面 | Hyprland（UWSM）+ niri（niri-session），greetd + tuigreet TTY |
| 变体 | NextKDE specialisation（Plasma Wayland + SDDM） |
| Shell | fish、bash/ble.sh、Starship、zellij |
| 终端 | Foot，由 Home Manager 管理，半透明背景与合成器模糊 |
| 音频 | PipeWire（PulseAudio/ALSA）；JACK 程序按需通过 `pw-jack` 启动 |
| Word、PowerPoint、Excel 默认打开 | ONLYOFFICE（WPS 手动启动，Bubblewrap 保护文件关联，Hyprland 下试用 120 DPI） |
| 文件夹默认打开 | 主桌面 Strata；NextKDE 变体 Dolphin |
| AI 工具 | Codex、Pi、Antigravity CLI/Agents、Paseo、Agent Reach、OpenCLI、mcporter、DSH-X、Mnemon；Token Monitor 宿主 Nix 包 |
| 电子书与资料 | Papers（PDF）、Foliate（电子书）、Zotero 文献管理；[DigUp](wiki/productivity/digup.md) 本地语义文件搜索（主桌面 `Super+Shift+Space`） |
| 面板 | Noctalia，可切换 Caelestia |
| 深浅模式 | Darkman 状态/portal + Matugen 运行时配色 |
| 输入法 | fcitx5 + Rime / WeTypeX（上游 flake，配置见 `host/base/input-method.nix`） |
| 网络 | mihomo TUN（本机 Sub-Store 生成与有效快照）+ Gist 模板分发 + nftables + Avahi mDNS 主机发现 + Tailscale |
| 配置方式 | NixOS + Home Manager，禁止手改生成配置 |

## 目录

```text
flake.nix                 # inputs、outputs、主机入口
host/
├── base/                 # 两个桌面变体共享的系统层与 Home Manager 集成
├── de/                   # 主 DE 的 sessions、portal、greeter
└── nextkde/              # NextKDE 系统层：default.nix（变体入口）、desktop.nix
home/
├── home.nix              # 主 DE HM 入口（base + theme/ + de/）
├── base.nix              # 共享 HM 入口
├── theme/                # 颜色/壁纸/主题域（base、gtk-matugen、runtime、kde-runtime、wallpaper）
├── de/                   # Hyprland、niri、Foot、桌面 Shell
├── nextkde.nix           # NextKDE 变体 HM 入口（base + KOS shell/锁屏 + KDE 取色分发 + KMusic）
├── env/                  # Shell、系统工具、OneDrive
├── dev/                  # 编辑器、AI、开发工具、容器
├── productivity/         # 办公、通讯、文件管理（主 DE 保留 Strata）、图像工具、CAD/EDA/3D、Yazi
└── leisure/              # 浏览器、影音、游戏
local-deriv/              # 不在 nixpkgs 的本地包
checks/                   # flake 检查入口：已有测试与仓库结构校验
scripts/                  # 仓库维护工具（来源映射检查、flake 候选源码）
tests/                    # Python 同步器测试与 Lua 事件 mock
wiki/                     # 操作手册与来源映射
memory/                   # 本地决策卡与硬件约束（不进 Git）
.agents/skills/           # 项目专用 skills
~/.agents/skills/         # 用户级共享 skills
```

本机 Sub-Store 操作说明：[`wiki/networking/sub-store.md`](wiki/networking/sub-store.md)。

Tailscale 首次登录与连通性检查：[`wiki/networking/tailscale.md`](wiki/networking/tailscale.md)。本机 Mihomo 对 Tailscale 公共服务域名返回真实 IP，避免登录连接绕过 TUN 后访问 Fake-IP 超时。Paseo 直连仅在 `tailscale0` 放行 TCP 6767，不将该端口暴露到物理接口。

Hyprland 滚动布局的单窗默认居中占显示器逻辑尺寸的 75%，多窗列宽默认约为三分之二；详见 [Hyprland 使用指南](wiki/desktop/hyprland.md#滚动布局-scrolling-layout)。

Hyprland 窗口焦点通过点击或快捷键切换，鼠标移过窗口不会自动抢焦点。

## 应用配置

```bash
cd ~/myNixOSConfig
nh os switch --hostname MechRevo-NixOS .
```

日常使用 Git flake `.`：读取已跟踪文件的工作树内容，包括未提交的修改。不要对仓库根目录使用 `path:.`：它不遵守 `.gitignore`，本地 `memory/`、工具状态甚至 `.git` 都可能被复制进通常本机用户可读的 Nix store。需要验证未跟踪的新文件时，先[按文件名生成临时候选](wiki/architecture/flake.md#未跟踪文件的候选源码)，不要为了验证而暂存。

Codex 修改后只运行检查，不自动应用系统配置。结构性修改使用：

```bash
nix-instantiate --parse <file>
nixos-rebuild dry-build --flake .
```

sudo 免密仅保留 `/run/current-system/sw/bin/nixos-rebuild`；`nix` 和通用文件操作恢复常规 sudo 认证。保留的重建入口仍具有完整系统维护权限，详见[安全说明](wiki/security/index.md#用户权限与访问控制)。

统一检查由 `checks/default.nix` 维护，运行时依赖跟随 `flake.lock`：

- `mihomo-config-sync`：已有的 Python 同步器测试，不读取真实订阅或操作运行中的代理。
- `hyprland-policies`：`tests/` 目录中的 Lua 事件 mock，不启动或连接桌面会话。
- `theme-apply`、`theme-activation`：在临时 HOME 验证 Strata 与 Fcitx5 主题切换保留用户偏好，以及主桌面和 NextKDE 的 HM 主题激活预演；不连接活动桌面。
- `repository-structure`：核对 Wiki 来源路径、文档和模块覆盖，以及重复的 YAML 条目。

```bash
nix flake check .
# 只运行来源映射检查：
nix build .#checks.x86_64-linux.repository-structure --no-link -L
# 使用锁定版本的格式化工具检查指定文件：
nix fmt -- --check flake.nix
```

这些检查不应用系统配置；`nix flake check --no-build` 只检查求值，不运行测试。Lua mock 也不替代桌面运行验证。本地 `memory/` 不进入 flake 检查，卡片核验方式见 [Flake 配置管理](wiki/architecture/flake.md#统一检查入口)。

## 常用入口

- [Wiki 首页](wiki/README.md)：按组件查找使用和排障说明。
- [GUI 权限授权](wiki/services.md#权限与安全)：KDE 官方认证弹窗、Howdy 扫脸提示、密码回退及故障排查；日常 root shell 使用 `sudo -i`。
- [Wiki 来源清单](wiki/_sources.yaml)：Nix 模块与文档的映射。
- [Memory 索引](memory/INDEX.md)：查询非显而易见的配置决策。
- [项目约束](wiki/constraints.md)：包管理、变体、secrets 和验证规则。
- [Nix 手工打包](wiki/dev/nix-packaging.md)：`$nix-packaging`、本地派生和验证流程。
- [Agent Reach 与 OpenCLI](wiki/dev/agent-reach.md)：平台访问、Chrome 扩展连接与字幕提取。
- [桌面 Computer Use](wiki/dev/computer-use.md)：agent-sh 与 hypruse 两套驱动、Pi 接线和场景分工。
- [Token Monitor](wiki/dev/token-monitor.md)：宿主 Nix 包（2026-12-28 自 Arch 容器迁移）、登录自启、托盘弹窗与 Noctalia 连接。
- [Distrobox](wiki/dev/distrobox.md)：容器镜像、持久化 home、共用 Fish 配置与各环境独立的 PATH，以及 Home Manager 管理的容器启动器入口。

## 约束

- 系统级配置放 `host/`，用户级配置优先放 `home/`。
- `hardware-configuration.nix` 自动生成，不手动大改。
- secrets 放 `/persist/secrets/` 或 sops 加密文件，不进 git。
- Mihomo 的 bootstrap 沿用 `host/secrets/mihomo-gist.yaml` 中的加密数据；旧 Gist URL 不再部署。服务与更新集中在 `host/base/mihomo.nix`，运行快照保存在 systemd 管理的 `/var/lib/mihomo-config`，Sub-Store 数据库保存在 `/var/lib/sub-store`。
- 双机场的规则、DNS 和 TUN 在 Secret Gist 的 `mihomo-template.yaml` 编辑，Sub-Store 生成脚本 `dual-provider-mihomo.js` 与 `android-magicdns.js` 同样由该 Secret Gist 版本管理；独立 Sub-Store 实例读取模板和订阅生成成品，本机 NixOS 定时直接消费本机生成结果，Windows 客户端订阅 `mihomo-dual.yaml`，Android 客户端订阅独立成品 `mihomo-android.yaml`。NixOS 消费完整生成配置，除注入本机控制端与密钥外，还通过深拷贝覆写为 Tailscale 流量与 MagicDNS 绑定 `tailscale0`；服务和防火墙仍由 Nix 管理，rebuild 不覆盖 Sub-Store 订阅数据；各实例状态独立保存（仅唯一自动端启用定时发布与备份）。
- 修改、生成、发布、三端更新和加密恢复见 [Mihomo 配置修改与分发](wiki/networking/mihomo-distribution.md)；本机服务的打开、恢复与停止见[本机 Sub-Store](wiki/networking/sub-store.md)。
- 任务分支使用 `feature/`、`fix/`、`docs/` 等用途前缀，禁止工具名称前缀。
- 投稿包在 `~/Projects/nix/nixpkgs-maintain` 开发。Strata 1.0.0 暂用独立 `strata-nixpkgs` input 跟随 fork 的 `feature/strata` 分支，由 `flake.lock` 固定每次更新的版本；个人 Matugen 链保留在 `home/theme/`，官方频道可用后移除临时 input。
- Hyprland 的 ScrollOverview 与 Dynamic Cursors 通过源码 inputs 跟踪上游 main，由 `flake.lock` 锁定，统一使用系统 Hyprland 构建；更新和实际编译检查见 [插件维护](wiki/desktop/hyprland.md#光标)。

浏览器与凭据：Hyprland/niri 和 NextKDE 共用 KWallet，Chrome 固定使用 `kwallet6`。更新后需重新登录图形会话；使用与验证见 [共享凭据存储](wiki/desktop/keyring.md)。
