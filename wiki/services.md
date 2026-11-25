---
title: 系统服务
category: 顶层
tags: [systemd, pipewire, bluetooth, cups, flatpak, networkmanager, mihomo, sub-store, avahi, mdns, howdy, polkit, power-profiles, tlp, amdgpu]
updated: 2026-11-25
---

# 系统服务

systemd 服务总览：网络与代理、音频、蓝牙、打印、电源管理、生物识别与权限。系统级配置按职责放在 `host/base/services.nix`、`host/base/network.nix`、`host/base/mihomo.nix` 与 `host/base/sub-store.nix`，会话级 polkit agent 由 `home/de/polkit.nix` 管理。

## 目录

1. [服务编排总览](#服务编排总览)
2. [网络与代理](#网络与代理)
3. [本机 Sub-Store](#本机-sub-store)
4. [音频 / 蓝牙 / 打印](#音频--蓝牙--打印)
5. [电源与存储维护](#电源与存储维护)
6. [生物识别 Howdy](#生物识别-howdy)
7. [权限与安全](#权限与安全)
8. [常用命令](#常用命令)
9. [故障排查](#故障排查)
10. [相关链接](#相关链接)

## 服务编排总览

```mermaid
sequenceDiagram
participant Boot as "引导(systemd-boot)"
participant Kernel as "内核(含 amdgpu 参数)"
participant Systemd as "systemd"
participant Net as "NetworkManager"
participant SSH as "OpenSSH"
participant Proxy as "Mihomo(TUN)"
participant Desktop as "Hyprland/Noctalia"
participant Services as "PipeWire/蓝牙/CUPS/电源/Howdy"
Boot->>Kernel : 加载内核与参数
Kernel-->>Systemd : 启动系统服务
Systemd->>Net : 启用网络管理
Systemd->>SSH : 启动远程访问
Systemd->>Proxy : 渲染配置并启动TUN模式
Systemd->>Services : 启动多媒体/外设/电源等
Systemd->>Desktop : 启动图形会话
Note over Proxy,Desktop : 流量经TUN走代理，桌面应用通过系统代理或环境变量生效
```

## 网络与代理

`host/base/network.nix` 定义主机名、NetworkManager、Avahi mDNS 与 OpenSSH（开启密码认证便于远程登录）。核心是 Mihomo TUN 代理：

- `services.avahi` 广播 `MechRevo-NixOS.local` 及本机地址，局域网内的 SSH 客户端可以使用主机名而不是 DHCP 地址。
- `services.avahi.nssmdns4` 让本机程序解析 IPv4 `.local` 名称；防火墙由模块自动放行 mDNS UDP 5353。
- `services.tailscale` 在主桌面与 NextKDE 启动客户端及 `tailscaled` 服务，放行 UDP 41641；首次手动登录，保留现有 DNS。操作见 [Tailscale](networking/tailscale.md)。
- `host/base/mihomo.nix` 使用原生 `services.mihomo` 以 `tunMode` 运行，WebUI 使用 `zashboard`。
- Mihomo 由 `mihomo-config-seed.service` 准备启动配置，更新由 `mihomo-config-update.service` 处理；敏感凭据通过 systemd credential 传递，运行状态保存在 `/var/lib/mihomo-config/`。
- seed 从快照或 bootstrap 合成并校验启动配置；update 每 6 小时请求本机 Sub-Store，用最新 Gist 模板和机场节点生成成品，消费完整结果，仅注入本机控制端和密钥，校验并热加载。仅 update 启动并等待 Sub-Store，Mihomo 启动不依赖它。模板和运行时流程见 [Mihomo 配置修改与分发](networking/mihomo-distribution.md)。
- 开启 IPv4/IPv6 转发，启用 `nftables` 防火墙，仅放行必要端口（如 LocalSend TCP/UDP 53317、Lan Mouse UDP 4242 等，信任 `Meta` 接口）。
- 跨设备键鼠与音频共享：`home/productivity/comms.nix` 提供 `lan-mouse` 包与用户级 `lan-mouse.service`（随 `graphical-session.target` 独立运行 `lan-mouse daemon`，开关 GUI 不中断共享），以及用户级 `audio-cast.service`（通过 PipeWire 原生 RTP 单播以 24-bit/48kHz 无损 PCM 将音频投送至 `MyLabWin.lan:46000`，离开局域网自动静默退出）。
- 附带网络诊断工具：`dnsutils`、`iputils`、`tcpdump`、`mtr`、`nmap`、`iperf3`、`ethtool`、`iptables`。

详细代理配置见 [Mihomo 代理](networking/mihomo.md)。

## 本机 Sub-Store

`host/base/sub-store.nix` 声明本机回环监听的 Sub-Store 服务，使用独立系统用户和 systemd 管理的 `/var/lib/sub-store` 状态目录，不添加全局发布计划。旧数据已完成迁移，迁移兼容单元已移除。服务常驻供本机定时消费，Gist 发布与加密备份保持手动；正常 rebuild 不重写订阅数据库。运行 `systemctl status sub-store.service` 可查看状态和管理地址。打开、恢复与停止步骤见[本机 Sub-Store](networking/sub-store.md)。

## 音频 / 蓝牙 / 打印

`host/base/services.nix`：

- `services.pipewire` 启用，并开 PulseAudio 兼容与 ALSA（含 32 位），作为统一音频后端。
- JACK 程序用 `pw-jack <程序> [参数]` 启动，仅为该进程及其子进程设置兼容库路径；
  不再使用已弃用的 `services.pipewire.jack.enable` 注入全局 `LD_LIBRARY_PATH`。
  应用配置后重新登录，让旧会话中的全局库路径退出环境。
- `hardware.bluetooth` 启用且 `powerOnBoot`，开机自动上电。
- `services.printing`（CUPS）提供系统级打印。
- `services.gvfs` 启用虚拟文件系统，配合 `ntfs3g` 挂载 NTFS。udiskie 仅在主 DE 启用；NextKDE 使用原生设备挂载机制。
- `environment.systemPackages` 提供 `ntfs3g` 和当前 PipeWire 包的 `jack` 输出（`pw-jack`）。Strata 的 `bubblewrap` 和工具搜索路径由独立包提供，不再要求系统额外安装。
- `services.flatpak.enable` 提供用户级 Flatpak 的系统运行时；具体应用仍按主要用途放在对应的 Home Manager 模块。

## 电源与存储维护

电源管理由系统层 `host/base/tlp.nix`（**TLP 1.10.2**）与会话层 `home/env/power-actions.nix` 组成。
原来的 `power-profiles-daemon`（ppd）与自写策略 `host/base/power.nix`（`powerPolicy.*`）已整块删除：
自写策略要自己维护阈值、udev 触发、timer、hold 保护和 DPM 同步，而这些 TLP 已经原生覆盖，
只剩「TLP 不按电量自适应」这一件事需要我们补。

`services.tlp.pd.enable = true` 让 TLP 提供 ppd 兼容的 D-Bus（`net.hadess.PowerProfiles` 与
`org.freedesktop.UPower.PowerProfiles` 两个名字都装），桌面面板照旧能读能切；同时
`services.power-profiles-daemon.enable = false`（NixOS 模块对二者有冲突断言，不能同时开）。
Nix 侧只暴露三个选项：`powerTlp.enable`（默认 `true`）、`powerTlp.maxFreq`（默认 `5137904` kHz =
本机 `cpuinfo_max_freq` / `amd_pstate_max_freq`）与 `powerTlp.powerSaverMaxFreq`（默认 `2400000` kHz）。

**档位由 TLP 参数后缀决定**：`_ON_AC` = performance 档、`_ON_BAT` = balanced 档、`_ON_SAV` = power-saver 档。
**没有 `_SAV` 后缀的特性在省电档回落到 `_BAT` 值**；TLP 没有内建默认值的参数必须三档都写，否则档位行为不确定。
TLP 是唯一事实源：手动、面板、`power-actions` 读写的都是同一份 profile。

**两态项跟的是「档位」而不是「电源」**：`_ON_AC` 参数在 performance 档生效、`_ON_BAT` 在 balanced 档生效、
power-saver 档若没有 `_SAV` 就回落到 `_ON_BAT`。也就是说**插着电但处于均衡档时，走的仍是"电池那套"省电值**，
只有手动切到 performance 档才放开。实测同一台机器切档看 PCIe / NVMe runtime PM：balanced 与 power-saver 档下
39 个 PCIe 设备 `power/control=auto`、NVMe 为 **auto**（空闲断电）；performance 档变成 36 个 `on`、
NVMe 为 **on**（保持通电）。

| 档位 | governor | EPP | boost | `scaling_max_freq` | 核显 DPM | ABM |
| --- | --- | --- | --- | --- | --- | --- |
| performance（**仅手动**） | `performance` | `performance` | `1` | `5137904` | `auto` | `0` |
| balanced（默认） | `powersave` | `balance_performance` | `1` | `5137904` | `auto` | `0` |
| power-saver | `powersave` | `power` | `0` | **`2400000`** | `low` | `1` |

上表为真机 `tlpctl set` 后读 sysfs 的实测值，三档往返切换两次结果一致；三档 `scaling_min_freq` 都是 `1100980`。

**关键坑（真机踩过）：`CPU_SCALING_MAX_FREQ_*` 只写「非空且非 0」的值。**
TLP 源码 `func.d/10-tlp-func-cpu` 的判断是 `[ -n "$maxfreq" ] && [ "$maxfreq" != "0" ]`，
所以如果均衡/性能档写成 `0`（想表达"不修改"），省电档把 `scaling_max_freq` 压到 2.4GHz 后，
**切回均衡/性能档时没人把它写回去**，2.4GHz 会一直粘住。
修法就是均衡/性能档显式写 `powerTlp.maxFreq`（`5137904`），只有省电档写 `powerSaverMaxFreq`（`2400000`）；
六项 `CPU_SCALING_MIN_FREQ_*` 全是 `0`（不修改），保留内核默认的最低非线性频率 `1100980`。

行为开关（写死在 `host/base/tlp.nix`，故意不让 TLP 自己动）：

- `TLP_DISABLE_DEFAULTS=0`：保留 TLP 自家的省电默认。
- `TLP_AUTO_SWITCH=0`：不让 TLP 按插拔自动切档——自动决策统一交给会话层，避免两个改档者互相覆盖。
- `TLP_PROFILE_DEFAULT=BAL`、`TLP_PROFILE_AC=BAL`、`TLP_PROFILE_BAT=BAL`：双保险，**永不自动进 performance**。
- `WIFI_PWR_ON_AC/BAT = "off"`：TLP 默认会在电池上开 wifi 省电，Intel AX200 上这是常见的卡顿来源，故钉死关闭（「wifi 别管」）。
  `tlp-stat -c` 可见这两行；`/sys/class/net/<if>/device/power/control = auto` 是 PCIe runtime PM，与 wifi 省电是两回事。
- ABM 三项（`AMDGPU_ABM_LEVEL_ON_AC/BAT/SAV` = `0/0/1`）在本机是**空操作**：核显没有暴露
  `/sys/class/drm/*/device/amdgpu/panel_power_savings` 节点，TLP 静默跳过；保留是为了换机型/内核后能生效。

`TLP_DISABLE_DEFAULTS=0` 会保留 TLP 自带的省电项：PCIe ASPM、PCIe 设备空闲断电、硬盘空闲挂起、
声卡省电、USB autosuspend。本机是纯 NVMe，机械盘相关项（APM/降速）不适用。

自动策略只有一条，由用户侧 `power-profile-actions.timer`（每 30s 跑一次 `power-actions run`）执行：

- 用电池且电量 **< 40%** → 省电档
- 插电且电量 **≥ 60%** → 均衡档
- 其余 → 不动（40% 与 60% 之间是 20% 的滞回带）

语义要点：

- **只自动在 balanced ↔ power-saver 之间切，永不自动进 performance**；性能档只由人手动开。
- **边沿触发**：只在「跨过阈值」那一刻动手，用户在同一区间里手动选的档位不会被下一轮顶掉；不处理 TLP profile hold。
- `run`、`mode`、`apply`、`revert` 共用一个运行时独占锁，避免定时策略与手动操作交错覆盖档位、band 或恢复记录；`status` 也持同一把锁读取一致快照。
- 实机日志样例：`电量策略: 插电 100% >= 60%，档位 -> balanced`。
- **会话锁屏时策略切档会失败**（polkit 要求 active 会话）：脚本不推进 band 游标，解锁后下一轮（30s 内）自动重试，无需手动补救。

手动与游戏入口：

| 做什么 | 怎么做 |
| --- | --- |
| 切档（桌面面板） | tlp-pd 提供的 ppd 兼容 D-Bus，Noctalia / KDE 电源菜单直接可用 |
| 切档（CLI） | `tlpctl set performance` / `balanced` / `power-saver`（普通用户即可，polkit `allow_active`） |
| 统一封装 | `power-actions mode <档位>`（同一件事的封装，并**立刻**同步会话层） |
| 状态一览 | `power-actions status`、`tlpctl get`、`tlpctl list` |
| 游戏提性能 | 用户自己手动切 performance；本配置不用 gamemode |
| 改均衡/性能档 CPU 上限 | `host/base/tlp.nix` 的 `powerTlp.maxFreq`（必须等于本机 `cpuinfo_max_freq`，见上文坑） |
| 改省电档 CPU 上限 | `host/base/tlp.nix` 的 `powerTlp.powerSaverMaxFreq` |
| 改会话层行为 | `home/env/power-actions.nix` 的 `powerActions.*`（`darkMode` / `hyprlandEffects.keywords` / `pauseUserUnits` / `pollSeconds`） |

- `power-profile-actions.timer`（30s）跑 `power-actions run`：先电量策略、再会话对齐。
- `tlp-stat -s` 显示 `TLP profile = balanced/BAT`——这里的 `BAL` 是旧 `BAT` 模式的映射，**不是**"正在用电池"；
  同处还会显示 `tlp-pd = enabled, running`。

### 排障与回滚

| 目的 | 命令 |
| --- | --- |
| 有效配置 | `tlp-stat -c`（可核对 `WIFI_PWR_ON_*` 等生效值） |
| 模式与电源 | `tlp-stat -s` |
| CPU 状态 | `tlp-stat -p` |
| 核显状态 | `tlp-stat -g` |
| 档位 | `tlpctl get` / `tlpctl list` |
| 频率上限是否真的切了 | `cat /sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq` |
| 会话层状态 | `power-actions status` |
| 定时器日志 | `journalctl --user -u power-profile-actions -n 20` |

- **离开省电档后 CPU 仍被卡在 2.4GHz**：就是 `CPU_SCALING_MAX_FREQ_*` 写成了 `0` 的旧坑，按上文改成 `powerTlp.maxFreq`。
- **新建的 `.nix` 文件没进 git 时 rebuild 看不到**：`nixos-rebuild --flake /home/lishangshui/myNixOSConfig`
  只读 Git 已跟踪的文件，会报 `Path 'host/base/tlp.nix' ... is not tracked by Git`。验证时生成[显式点名新文件的临时候选](architecture/flake.md#未跟踪文件的候选源码)，不要直接复制整棵仓库或为验证暂存文件。
- 回滚：启动菜单选上一个 system generation，或 `sudo nixos-rebuild switch --rollback`。
- 软关：把 `host/base/tlp.nix` 的 `powerTlp.enable = false`（等价的 `TLP_ENABLE=0`）再 rebuild。

### 会话层动作（`power-actions`）

用户侧 `power-profile-actions.timer` 每 30s 执行一次档位检查，配置在 `home/env/power-actions.nix`，外置脚本实现见 `home/env/scripts/power-actions.sh`。定时器由 `graphical-session.target` 启动，定时器与动作服务都通过 `PartOf` 随图形会话停止；动作服务还用 `Requisite` 要求图形会话已启动，避免 linger 用户管理器在注销后继续执行策略。

| 进入 `power-saver` | 离开 `power-saver` |
| --- | --- |
| `darkman set dark`（已经是 dark 就不动） | **什么都不做**——交给 darkman 自己的日出/日落调度；手动切回用 `Super+Shift+D` |
| 关闭阴影与动画（`decoration:shadow:enabled`、`animations:enabled`）、把窗口透明 `decoration:active_opacity` / `inactive_opacity` → `1.0`；模糊**不关**，改成便宜参数（`decoration:blur:size` → `5`、`decoration:blur:passes` → `2`） | 按进入时保存的**原值**恢复（本机透明 `0.88` / `0.82`、模糊 `15` / `4`，来自 `home/de/hyprland.nix`） |
| 暂停 `pauseUserUnits`（默认 `onedrive`）里本来就 active 的单元 | 启动之前停掉的单元 |

- 深色切换与用户单元暂停在**进入省电档**时执行，失败项写入 state，后续轮询只重试未完成项；成功后不重复执行，避免 `darkman set` 每 30s 触发 theme-apply（Matugen 重渲染 + 重启 fcitx5）。Hyprland 特效仍每轮检查并纠正漂移。
- 离开省电档或执行 `revert` 时取消未完成的深色切换，恢复进入时原本 active 的单元（即使暂停命令曾报错）；恢复失败的条目保留到下轮重试。`revert` 后暂停会话动作，直至档位变化或显式 `mode` / `apply`。
- 关/开特效与透明走 `hyprctl eval 'hl.config({…})'`：0.56 的 Lua 解析器下旧的 `hyprctl keyword` **不生效但退出码仍是 0**，所以脚本按输出是否为 `ok` 判定成败；读值仍用 `hyprctl -j getoption`（bool 型是 `"bool": true`，int 型是 `"int": N`，float 型是 `"float": 0.88`，要按类型解析）。
- **省电档为什么不关模糊、而是调便宜**：`foot`（`alpha=0.8`）、Noctalia 的 bar/panel、fcitx5 候选窗都是**应用自己画的半透明**，把 `decoration:blur:enabled` 关掉后它们就直接透出桌面（观感像"变透明"），比留着模糊更难看。成本模型（源码 `blurFramebufferWithDamage`）：强度 ≈ `size × 2^passes`，开销 ≈ `2 × passes` 次全分辨率 draw（**与 `size` 几乎无关**），硬上限 `size ≤ 40`、`passes ≤ 8`（超了会被 clamp）。本机原值 `15 / 4`（半径 240、8 次 draw）→ 省电档 `5 / 2`（半径 20、4 次 draw，模糊开销减半）。想更"挡"先加 `size`（几乎免费），不够再加 `passes`。
- 排障顺序：`power-actions status` → `journalctl --user -u power-profile-actions -n 20` → `power-actions revert`。
- niri 会话没有 `hyprctl` 运行时接口，特效那部分自然空操作；NextKDE 明确关闭 Darkman 与 Hyprland 动作，保留公共电量策略和用户单元暂停行为。

本机做不到的：EC 性能档与风扇曲线（没有 ACPI `platform_profile`）、电池充电阈值——BAT0 既没有
`charge_control_start_threshold` / `charge_control_end_threshold`，也没有 `charge_behaviour`；
TLP 日志里那句 `Setting battery charge thresholds...done.` 是通用输出，实际什么都没设。

其余：

- `upower`：电池/电源状态管理。
- `fstrim` 定期 TRIM，保持 SSD 性能与寿命。
- `fs.inotify.max_user_watches = 524288`：提升文件监听上限，满足大型项目开发监控需求。

## 生物识别 Howdy

`services.howdy` 启用 IR 红外人脸解锁，摄像头使用稳定路径 `/dev/v4l/by-path/pci-0000:64:00.4-usb-0:1:1.2-video-index0`，格式 `v4l2`，`dark_threshold = 100`。路径配置在 `settings.video.device_path`；本机 RGB 与 IR 接口共享 `by-id` 名称，因此使用区分接口的 `by-path`。基础层通过 `security.pam.services` 以 `sufficient` 控制集成到 sudo / su / login，主 DE 专属的 greetd / noctalia 由 `host/de/greeter.nix` 接入。PAM 细节见 [PAM 认证](security/pam.md)。

Howdy 专用的 OpenCV 保留 GTK 测试窗口与 V4L2 摄像头支持，只关闭未使用的 VTK 三维可视化依赖。此设置位于 `host/base/services.nix` 的 `services.howdy.package`，不改变其他应用使用的 OpenCV，也不改变 PAM 认证规则。

## 权限与安全

- `security.polkit` 启用，主 DE 会话在 `host/de/greeter.nix` 添加规则允许 `wheel` 组用户应用 Noctalia 外观（`org.noctalia.greeter.apply-appearance`）。
- 图形程序请求管理员授权时，由官方 `polkit-kde-agent-1` 显示认证窗口。Home Manager 在 `home/de/polkit.nix` 定义 `plasma-polkit-agent.service`，随 `graphical-session.target` 启停；Noctalia 与 Caelestia 切换不影响它。Noctalia 内置代理保持关闭，同一会话只运行一个认证代理。
- polkit-1 的 PAM 服务继续接入 Howdy：先尝试人脸，失败后回退到密码。`core.detection_notice` 保留识别过程提示；KDE 代理通过标准 PolkitQt/libpolkit-agent 接收并解码 PAM 消息，界面使用 KDE 自带翻译，不自定义认证文案或扫脸动画。
- 外观沿用主桌面的 Qt/Kirigami 主题，使用现有 qtct/Kvantum 与 WhiteSur 深浅配置；代理仅在自己的服务中取消 `QT_STYLE_OVERRIDE`（它的优先级高于 Qt Quick 设置），再通过官方环境变量 `QT_QUICK_CONTROLS_STYLE=org.kde.desktop` 明确选择 KDE 的 Qt Quick 控件样式，避免把 QWidget 的 `kvantum` 当作 QML 模块加载；设置仅作用于该服务，最终外观需登录后检查。窗口由上游布局决定，Hyprland/niri 按 `org.kde.polkit-kde-authentication-agent-1` 匹配浮动规则。使用官方包，不维护代理源码补丁。
- 主桌面的 polkit 认证辅助服务允许访问上述红外摄像头：关闭会隐藏摄像头的私有设备目录，保留上游严格设备白名单及其他保护，仅追加 Howdy 使用的设备读写权限。普通用户执行 `systemctl restart` 等受保护操作时，也会走这个授权入口。
- 日常需要 root shell 时使用 `sudo -i`，验证当前用户，可使用其人脸模型；`su` 默认验证 root，没有 root 模型时输入 root 密码。sudo 与 polkit 的认证缓存相互独立。
- `security.rtkit` 启用，提升实时音频任务优先级。
- 普通用户的 sudo 免密白名单在 `host/base/users.nix`，仅保留 `/run/current-system/sw/bin/nixos-rebuild`；`nix` 与通用文件操作使用常规 sudo 认证。重建入口仍有完整系统维护能力，作为用户明确保留的例外。

2026-11-13 的摄像头路径与设备访问配置已在真实请求中记录 Howdy `Login approved`；随后观察到旧 hyprpolkitagent 的崩溃、分数缩放文字截断和中文 PAM 提示未解码问题，因此改用 KDE 官方代理。PAM 认证策略与 sudo 规则保持原样。KDE 代理应用后，15:02 的真实请求已确认扫脸超时、中文密码提示解码及密码回退授权成功；KDE 代理下的扫脸成功、取消和主题切换仍需分别验收。

配置切换后检查 `systemctl --user status plasma-polkit-agent`，确认旧 hyprpolkitagent 已退出；若旧会话未完成服务交接，注销并重新登录。手动测试 `pkexec /run/current-system/sw/bin/true` 的扫脸成功、遮挡摄像头后的密码回退、取消授权，以及 1.5 倍缩放下的中文提示和长说明。密码必须由用户亲自输入；静态验证不等于真实认证验收。当前管理员身份来自 `wheel` 组，具体认证账户以弹窗显示为准。

## 常用命令

```bash
systemctl status <服务名>          # 查看状态
systemctl restart <服务名>         # 重启服务
journalctl -u mihomo --since "今天"  # 查看服务日志
nmcli device status               # 网络连接状态
```

## 故障排查

- **网络不通/代理异常**：检查 NetworkManager 连接与 nftables 放行；确认 mihomo 已启动、TUN 接口绑定成功；验证 sops-nix 是否成功注入环境变量。
- **无法远程登录**：确认 OpenSSH 启用且防火墙放行。
- **主机名无法解析**：确认 `avahi-daemon` 处于 active，使用 `avahi-resolve -4 -n MechRevo-NixOS.local` 或 `getent ahostsv4 MechRevo-NixOS.local` 检查；客户端与本机必须在允许 mDNS 的同一局域网内。
- **打印失败**：确认 CUPS 运行，检查驱动与队列。
- **蓝牙不可用**：确认蓝牙启用且 `powerOnBoot`，检查设备节点与权限。
- **电源管理异常**：`tlp-stat -s` 看模式与电源、`tlp-stat -c` 看有效配置，`systemctl status tlp` 看服务；`upower` 只管电池状态。
- **Howdy 无法识别**：确认视频设备路径、PAM 集成与摄像头可用性。
- **sudo 扫脸正常，GUI 只要求密码**：检查 `journalctl -b -t pam_howdy`；若出现 `not possible to open camera`，检查 `systemctl cat polkit-agent-helper@.service` 的设备隔离及放行路径，并确认 `/etc/howdy/config.ini` 的 `[video]` 指向同一个红外设备。无需重新录入人脸来处理设备访问失败。
- **扫脸成功却报 `Not authorized`**：同时检查 `journalctl -b -t pam_howdy` 和 `journalctl --user -b -u plasma-polkit-agent`。若仍看到旧 hyprpolkitagent 弹窗或其崩溃日志，先确认配置已应用、旧代理已退出；不要以放宽授权规则处理界面故障。
- **KDE 代理报 `module "kvantum" is not installed`**：这是 Qt Quick 样式选择错误，弹窗加载失败可导致代理崩溃和 `Not authorized`，请求尚未进入人脸认证。检查 `systemctl --user show plasma-polkit-agent -p Environment` 是否包含 `QT_QUICK_CONTROLS_STYLE=org.kde.desktop`，并用 `systemctl --user show plasma-polkit-agent -p UnsetEnvironment` 确认排除了 `QT_STYLE_OVERRIDE`；修改由 Home Manager 管理的服务配置并应用，不要修改 PAM 或授权规则。
- **GUI 授权没有认证窗口**：确认当前图形会话中 `plasma-polkit-agent.service` 正在运行，并检查 PAM 的 `polkit-1` 服务；shell 切换不应停止该会话服务。
- **构建 Howdy 时 VTK 报 `Could not find the PEGTL external dependency`**：Howdy 的包定制关闭其不需要的 VTK 依赖以避开此故障；无需在宿主机额外安装 PEGTL。后续升级 nixpkgs 时，先验证默认包能否构建，再决定是否移除此定制。检查时构建实际服务包：`nix build .#nixosConfigurations.MechRevo-NixOS.config.services.howdy.package --no-link -L`。

## 相关链接

- [Mihomo 代理](networking/mihomo.md) — TUN 代理与 nftables 详解
- [本机 Sub-Store](networking/sub-store.md) — 本机订阅管理与发布服务
- [PAM 认证](security/pam.md) — Howdy 与 PAM 集成
- [Hyprland](desktop/hyprland.md) — GUI polkit 认证窗口的外观
- [部署与维护](deployment.md) — 服务生命周期与 rebuild
- [故障排除总览](troubleshooting.md)
- memory：[mihomo-tun-stack](../memory/cards/mihomo-tun-stack.md)
