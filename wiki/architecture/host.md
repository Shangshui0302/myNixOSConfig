---
title: 主机系统架构与启动流程
category: 架构
tags: [host, boot, hardware, compat, systemd, tty, greetd, tuigreet, amdgpu]
updated: 2026-12-26
---

# 主机系统架构与启动流程

## 目录
1. [简介](#简介)
2. [硬件抽象层](#硬件抽象层)
3. [引导与内核](#引导与内核)
4. [启动流程：从固件到桌面](#启动流程从固件到桌面)
5. [服务与依赖](#服务与依赖)
6. [适配其他硬件平台](#适配其他硬件平台)
7. [故障排查](#故障排查)
8. [相关链接](#相关链接)

## 简介

主机层（`host/`）负责从 BIOS/UEFI 到桌面环境的完整系统构建，涵盖硬件抽象、引导加载器、内核参数、systemd 服务与登录会话初始化。硬件抽象被拆分为两部分：由 `nixos-generate-config` 自动生成的设备清单，以及在 `host/` 层手工维护的驱动与服务策略。这一「自动检测 + 手工增强」的设计，使不同机器可通过替换硬件清单并复用 `host/` 策略实现「一次编写，多机部署」。

NextKDE 使用独立的 `host/nextkde/` specialisation，复用共享主机基础，通过 SDDM 登录 Plasma Wayland；操作与返回方式见 [NextKDE](../desktop/nextkde.md)。

## 硬件抽象层

`hardware-configuration.nix` 由 `nixos-generate-config` 扫描本机硬件生成，被 `host/default.nix` 导入作为硬件基线，包含：

- **initrd 可用模块**：`nvme`、`xhci_pci`、`thunderbolt`、`usb_storage`、`sd_mod`，保证早期能访问存储与 USB。
- **运行时模块**：`kvm-amd`（虚拟化）。
- **文件系统**：统一使用 UUID 绑定块设备，通过 btrfs 子卷组织 `/`、`/home`、`/nix`、`/persist`、`/var/log`；`/boot` 为 vfat 用于 EFI。
- **交换分区** 与 **CPU 平台/微码**：`nixpkgs.hostPlatform = x86_64-linux`，`hardware.cpu.amd.updateMicrocode` 跟随可再分发固件开关。

该文件顶部注释明确提示**不要手工修改**，变更应通过模块覆盖。`host/base/hardware.nix` 在其之上叠加 GPU 与外设策略：启用 `amdgpu` 驱动、声明 X server 视频驱动，并通过 udev 规则设置串口设备（`dialout` 组）权限。

运行时兼容层单独放在 `host/base/compat.nix`：其中的 `nix-ld` 与库列表为 AppImage 等非 Nix 二进制提供动态链接支持，避免把硬件策略和兼容策略混在一起。

此外，`host/base/compat.nix` 当前还集中放置 GNUstep、Python doc 和 QQ 的临时构建 backport。它们不属于硬件兼容策略，各有明确的上游移除条件，见下方「相关链接」。

```mermaid
flowchart TD
Start(["系统初始化"]) --> Mod["加载内核模块<br/>nvme/xhci_pci/thunderbolt/usb_storage/sd_mod/kvm-amd"]
Mod --> FS["挂载文件系统<br/>btrfs 子卷 @/@home/@nix/@persist/@log"]
FS --> Boot["挂载 /boot (vfat)"]
Boot --> Swap["配置交换分区"]
Swap --> FW["启用固件更新<br/>amd.updateMicrocode"]
FW --> End(["就绪"])
```

## 引导与内核

`host/base/boot.nix` 负责引导与内核参数：

- 启用 `systemd-boot`（EFI），允许写入 EFI 变量便于管理引导项。
- `/boot` 使用 vfat 并**覆盖**自动生成值，将 `fmask`/`dmask` 收紧为 `0077`（更严格的 EFI 权限）；设备名仍从 `hardware-configuration.nix` 合并继承。
- 加载 `ntfs3` 模块以支持 NTFS。
- 内核参数 `amdgpu.dcdebugmask=0x40000` 禁用面板固件的非线性亮度曲线，规避本机 Radeon 780M 亮度溢出导致的全黑问题（详见 memory 卡片）。

## 启动流程：从固件到桌面

main 变体使用 greetd + tuigreet 作为 tty1 登录界面（`greetd` PAM 含 Howdy 人脸识别），显示静态欢迎语，并从稳定路径 `/etc/greetd/wayland-sessions` 菜单启动 Hyprland (UWSM) 或 niri（过滤掉非-UWSM 的 `hyprland.desktop`，同时避免 `/nix/store/<hash>-desktops` 变动导致 `remember.user_session` 跨 rebuild 失效）。时间栏使用英文区域设置；为规避 tuigreet 0.11.x 的重复会话请求问题，用户菜单关闭，但仍保留记住用户名与按用户记住会话。旧的 kmscon 配置仍保留为注释，便于回退。

```mermaid
sequenceDiagram
participant Firmware as "BIOS/UEFI"
participant Bootloader as "systemd-boot"
participant Kernel as "Linux 内核"
participant Init as "systemd"
participant Services as "系统服务"
participant TTY as "TTY 登录 (greetd/tuigreet)"
participant Session as "用户会话 (Hyprland)"
participant Desktop as "桌面应用"
Firmware->>Bootloader : 启动引导
Bootloader->>Kernel : 加载内核与 initramfs
Kernel->>Init : 切换到根文件系统并启动 systemd
Init->>Services : 启动基础服务（网络、音频、电源等）
Services-->>TTY : greetd/tuigreet 准备就绪
TTY->>Session : 用户登录后启动会话
Session->>Desktop : 加载 Hyprland 与桌面组件
Desktop-->>User : 呈现桌面环境
```

## 服务与依赖

`host/base/services.nix` 与 `host/base/network.nix` 提供运行时能力：

- **音频**：PipeWire（PulseAudio 兼容 + ALSA）；JACK 程序按需通过 `pw-jack` 启动。
- **外设与电源**：蓝牙开机自动上电、打印、`services.tlp` + `services.tlp.pd`（ppd 显式关闭）+ upower、GVFS 文件虚拟化。
- **认证**：Howdy 人脸识别集成到 `sudo`/`su`/`login`/`greetd` 的 PAM 链。
- **存储**：`fstrim` 定时维持 SSD 性能；inotify 上限提升以适配 IDE/日志监控。
- **网络**：NetworkManager、OpenSSH、Mihomo（TUN 模式）、nftables 防火墙与内核转发。

服务依赖通过 systemd 精确声明，例如 Mihomo 服务在 `after`/`wants` 中依赖 `sops-install-secrets.service`，确保机密文件可用后再启动。

```mermaid
graph LR
SB["systemd-boot"] --> K["内核"]
K --> SD["systemd"]
SD --> SV["系统服务"]
SV --> TTY["greetd/tuigreet (TTY)"]
TTY --> HS["用户会话（Hyprland: UWSM / niri: niri-session）"]
HS --> APP["桌面应用"]
SV --> NET["NetworkManager/OpenSSH/Mihomo"]
SV --> AUD["PipeWire"]
SV --> IM["Fcitx5"]
```

## 适配其他硬件平台

- **AMD GPU 笔记本（本仓库场景）**：启用 `amdgpu` 与 32 位图形库，用内核参数绕开亮度曲线，启用 fstrim 与电源管理。
- **Intel/其他平台**：替换 GPU 驱动（如 `i915`/`intel-media-driver`），调整内核参数与固件包，保持相同的 btrfs 子卷布局与 UUID 挂载策略。
- **服务器/无头环境**：关闭桌面相关服务，保留网络、存储、虚拟化等必要能力。

变更时遵循最小化原则：优先通过模块覆盖，而非直接修改自动生成的硬件清单。

## 故障排查

- **无法进入桌面/黑屏**：确认 `amdgpu` 已加载，检查 `host/base/boot.nix` 中的 `dcdebugmask` 内核参数是否生效。
- **greetd 启动后立即退出**：检查 `journalctl -b -u greetd`。若命令中直接写 `LANG=... tuigreet`，应使用 `env LANG=... tuigreet`；greetd 会用 `exec` 包装 greeter 命令。
- **亮度异常（100% 全黑）**：确认亮度曲线已被内核参数禁用。
- **存储无法挂载**：核对 UUID 与 btrfs 子卷名是否与 `hardware-configuration.nix` 一致；确认 `/boot` 为 vfat 且权限正确。
- **登录失败**：检查 `host/base/users.nix` 中用户组（`wheel`/`networkmanager`/`video`/`dialout`），以及 PAM 链是否含 Howdy。
- **启动缓慢**：用 `systemd-analyze` 分析依赖树；检查是否有服务因等待外部资源（如 sops-nix 密钥）阻塞。
- **快速恢复**：若因内核参数无法启动，可在引导菜单临时移除；或回退到上一个良好代次（btrfs 快照）。

## 相关链接

- [系统架构总览](index.md)
- [Flake 配置管理](flake.md)
- [项目概述](../overview.md)
- AMD 内核为何留在 LTS：[../../memory/cards/amd-kernel-stay-lts.md](../../memory/cards/amd-kernel-stay-lts.md)
- 亮度曲线溢出与内核参数：[../../memory/cards/mechrevo-amd-backlight-curve.md](../../memory/cards/mechrevo-amd-backlight-curve.md)
- greetd/tuigreet 取代 kmscon 的决策：[../../memory/cards/greetd-tuigreet-tty.md](../../memory/cards/greetd-tuigreet-tty.md)
- 当前临时构建 backport 的移除条件：[../../memory/cards/cdaea047-build-backports.md](../../memory/cards/cdaea047-build-backports.md)
