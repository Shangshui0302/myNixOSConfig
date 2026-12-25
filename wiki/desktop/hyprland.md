---
title: Hyprland
category: desktop
tags: [wm, wayland, hyprland, scrolling-layout, workspace-overview, cursor]
updated: 2026-12-25
---

# Hyprland 使用指南

> **目录**
> 1. [基本概念](#基本概念)
> 2. [快捷键](#快捷键)
> 3. [触控板手势](#触控板手势)
> 4. [启动时自动运行](#启动时自动运行)
> 5. [常用工作流](#常用工作流)
> 6. [主题](#主题)
> 7. [故障排查](#故障排查)
> 8. [相关链接](#相关链接)

本机 Hyprland 配置基于 Lua (`~/.config/hypr/hyprland.lua`)，使用 **scrolling layout**（滚动列布局）。

**桌面 shell 切换**：默认 Noctalia（systemd 拉起；默认 shell 由 config.toml 的 `default` 指定），可运行时切到 Caelestia：`shell-switcher set caelestia|noctalia`（切换器配置 `~/.config/shell-switcher/config.toml`，见 `home/de/shell-switcher.nix`）。两个 shell 的 service 由切换器互斥启停，避免抢占 `org.freedesktop.Notifications` DBus。shell-switcher 二进制经 flake input 接入（`github:Shangshui0302/shell-switcher`）。

Hyprland 的 shell 相关快捷键经 `desktop-shell-action` 按 active service 分发，切换到 Caelestia 后仍使用同一套按键；工作区总览由 compositor 直接处理，不依赖桌面 shell。壁纸和 Matugen 配色继续沿用主桌面的统一管线。

**配色**：Hyprland 的 `fallback-colors.lua` 提供静态初始颜色，Matugen 在运行时覆盖边框与窗口组配色。Foot 在 `home/de/foot.nix` 单独定义固定深色背景、前景与高对比 ANSI 色板，颜色使用无前缀 hex；字体为 `Iosevka Nerd Font:size=12, Source Han Sans SC:size=12`。

**壁纸动态取色**：壁纸由 waypaper + awww 管理；切壁纸时 post_command 触发 Matugen（`-t scheme-content`）一次生成 Caelestia、Noctalia、Hyprland/niri、GTK 的配色。Noctalia palette 写完后会 `config-reload`；Hyprland 边框由 `hyprctl eval` 运行时下发，niri include 自动重读；Material-Gnome 的主桌面副本直接更新 `colors.css`，GTK 应用随即刷新。Foot 的配色与透明度由独立模块固定，不随壁纸改变。

### 图形授权窗口

需要管理员授权的图形操作由 KDE 官方 `polkit-kde-agent-1` 提示。认证窗口浮动居中，保留 Hyprland 圆角和入场动画；`plasma-polkit-agent.service` 随图形会话常驻，切换 Noctalia / Caelestia 不会停止它。Howdy/PAM 继续提供扫脸与密码回退，提示消息由标准认证库解码。外观使用现有 Qt/Kirigami 主题，不再生成 hyprtoolkit 专属配色或维护代理源码补丁。实际缩放、中文提示和认证交互仍需 rebuild 后人工验收，见[系统服务](../services.md#权限与安全)。

窗口规则精确匹配 KDE 应用标识 `org.kde.polkit-kde-authentication-agent-1`。完整配置依赖插件注册项，独立候选规则校验不代表整个桌面的运行验证。

## 基本概念

### 滚动布局 (Scrolling Layout)

窗口按列排列，工作区内容超出屏幕时可以左右滚动。单个平铺窗口（包括 scratchpad 中的窗口）独占布局槽，以伪平铺居中显示，默认宽、高各为显示器逻辑尺寸的 75%；窗口切换回单窗状态或配置重载时恢复这个默认尺寸。浮动窗口和真正的全屏窗口遵循 Hyprland 原生行为。

多个平铺窗口默认使用约三分之二屏宽，聚焦首列时停靠左侧，其余列（包括末列）遵循原生滚动与聚焦行为，不再强制靠右。左侧保留现有间距和边框，当前合计 7 px。可以照常手调列宽或使用 `Super + Ctrl + 0–9` 尺寸预设；布局不会持续覆盖手调值。全屏窗口独占一列。

### 工作区

共 10 个工作区（1–10），外加一个特殊工作区（scratchpad）。

### 工作区总览 (ScrollOverview)

`Super + G` 或 `Super + Tab` 打开或关闭 ScrollOverview。四指上下滑动使用同一插件的 overview 手势；它以纵向缩略图显示工作区，选择窗口后返回当前布局。插件由 Nix 随 Hyprland 加载，不需要手动运行 `hyprpm`。

插件源码通过 `scrolloverview-src` input 固定到上游 `a8dcca6`，由 `flake.lock` 记录源码哈希，`local-deriv/hyprland-scroll-overview.nix` 使用系统的 Hyprland 构建。旧版插件出现 `m_renderPass` 或 `KeybindManager.hpp` 等编译错误时，应核对插件与 Hyprland 的版本匹配；上游已提供 [Hyprland 0.57 适配](https://github.com/yayuuu/hyprland-scroll-overview/pull/88)。

2026-11-03 的运行崩溃已定位到后续 `ff6c2f9` 新增的装饰渲染钩子：Hyprland 0.57 复制 `renderRect` 入口时未重定位短跳转，会误入纹理钩子。本配置暂时固定在该变更之前的提交，不添加本地 C++ 补丁；保留概览和手势功能。上游解决后，修改 input 的 revision，再验证普通窗口绘制、概览开关与拖动，才能恢复跟踪 `main`。

### 光标

启用 `hypr-dynamic-cursors` 的分形态动效与 shake-to-find（快速摇动鼠标放大光标，`shake.effects = false` 避免晃动时叠加特效）：

- **日常 / 链接指针**（全局默认）：`tilt`（随水平移动速度轻微倾斜）
- **拖拽 / 抓取**（`grab`、`grabbing`、`move`、`all-scroll`、`dnd-ask`）：`stretch`
- **文本选择 / 准星 / 缩放边框**（`text`、`vertical-text`、`crosshair`、`cell` 及各类 `*-resize`）：`none`（保持不歪斜以便精准对准）

插件直接使用 `nixpkgs` 原包 `pkgs.hyprlandPlugins.hypr-dynamic-cursors`，随系统 Hyprland 同步配对并命中官方缓存。

指针主题为 **cat-cursors**（「普通的鼠标指针」V1.5 修复版，B 站 up「HappyCadogt」的猫咪主题，2026-12-21 起替换原 Bibata）。主题是纯 XCursor 格式，由 `home.pointerCursor` 提供到 `~/.local/share/icons` 与 `~/.icons`；Hyprland 在 hyprcursor 未命中时回退 XCursor 加载（与原 Bibata 相同路径），niri 等会话经 `XCURSOR_THEME` 同样生效，上述 dynamic-cursors 动效叠加在主题之上、与主题无关。官方包保留全部六档原生尺寸（24/32/48/64/96/128，闭包约 369MB；需减小时可给 `local-deriv/cat-cursors.nix` 的 `sizes` 传子集重新构建）。换尺寸需同时改 `home/theme/base.nix` 的 `home.pointerCursor.size` 与 `home/de/hyprland.nix` env 中的 `XCURSOR_SIZE`/`HYPRCURSOR_SIZE`（Hyprland 配置 env 优先于 HM 会话变量，只改前者在 Hyprland 下不生效）；当前为 48。想换回 Bibata 只需把该处的 `name`/`package` 改回 `Bibata-Modern-Classic` / `pkgs.bibata-cursors`。switch 后需重新登录会话才生效；NextKDE 下 GTK 应用同步生效，Plasma 自身光标仍由 kdeglobals 决定。主题素材与裁剪细节见 `local-deriv/cat-cursors/README.md`。

ScrollOverview 暂时固定在 `a8dcca6`，普通输入更新不会越过该提交；更新 `nixpkgs` 后可单独验证其编译兼容性：

```bash
nix build .#scrolloverview --no-link
nixos-rebuild dry-build --flake .
```

完整 `nix flake check` 已包含 ScrollOverview 编译检查，`--no-build` 和 dry-build 不执行编译。实际加载、总览、手势及摇鼠标效果仍需在应用配置并重新登录 Hyprland 后验证。

---

## 快捷键

> `Super` = Win/Command 键

**所有 `hl.bind` 都带 `{ description = "..." }`**：Noctalia 的键位速查面板读 `hyprctl binds` 的 `description` 字段，缺了就只有键位、没有功能说明。新增绑定时要保持这个习惯（`hl.bind(键, 动作, { description = "说明" })`；函数型写 `end, { description = "..." })`；已有 options 就合并进去，例如 `{ mouse = true, description = "..." }`）。
自检：`hyprctl -j binds | jq '[.[] | select(.description)] | length'` 应等于绑定总数。

### 启动应用

| 按键 | 功能 |
|------|------|
| `Super + W` | 终端 (foot) |
| `Super + E` | 文件管理器 (Strata) |
| `Super + C` | 剪贴板历史（Noctalia 面板 / Caelestia 用 `cliphist`+`fuzzel`） |
| `Super + Shift + C` | 删除剪贴板条目（Noctalia 清空历史 / Caelestia `cliphist delete`） |
| `Super + Space` | 应用启动器（Noctalia / Caelestia） |
| `Super + Shift + Space` | DigUp 内容搜索（小面板浮动，大结果窗口平铺） |
| `Super + Shift + P` | 控制中心（Noctalia / Caelestia utilities） |
| `Super + ,` | 设置面板（Noctalia / Caelestia Nexus） |
| `Super + D` | dashboard（仅 Caelestia；Noctalia 下无响应） |
| `Super + A` | 侧栏（仅 Caelestia；Noctalia 下无响应） |
| `Super + Shift + Q` | 会话菜单（仅 Caelestia；Noctalia 下无响应） |
| `Super + Shift + W` | 面板总开关：dashboard + OSD（仅 Caelestia） |
| `Super + Shift + Escape` | 锁屏（Noctalia session lock / Caelestia 自带锁屏） |
| `Super + Tab` | ScrollOverview 工作区总览 |
| `Super + Shift + D` | Darkman 切换深浅模式 |

窗角半径由 `decoration.rounding = 15` 决定，对齐 Caelestia 屏幕边框的内圆角（`border.rounding 25 − border.thickness 10`）；niri 侧同值。

**注**：Caelestia 向 Hyprland 注册了 22 条全局快捷键（`caelestia:launcher`、`caelestia:showall` 等），但 `hl.dsp.global("caelestia:xxx")` 这条派发在当前构建下按了没反应，因此本配置的按键统一走 `desktop-shell-action` → shell IPC，不使用 global 派发。

### 截图

| 按键 | 功能 |
|------|------|
| `Print` | 全屏截图（自动保存 + 复制到剪贴板） |
| `Shift + Print` | 区域截图（Swappy 编辑后保存 + 复制） |
| `Super + Shift + Print` | 区域截图并复制（Noctalia `screenshot-region` / Caelestia AreaPicker，不进 Swappy） |

截图保存在 `~/Pictures/Screenshots/YYYY-MM/` 目录下。
手动启动 Swappy 时默认保存到 `~/Pictures/`；使用 `swappy -f 图片` 打开图片时，保存目录跟随原图；通过区域截图快捷键启动时，保存目录跟随截图脚本，使用当月子目录。

### 录屏

`caelestia record`（`caelestia record -s` 带声音、`-r` 区域、`-p` 暂停/继续）输出到 `~/Videos/Recordings/recording_<时间戳>.mp4`。

后端是 `gpu-screen-recorder`，它的 KMS helper 需要 `cap_sys_admin`。**它的启动路径写死调用 `pkexec`**，而 NixOS 的 pkexec 默认不 setuid，且 setuid pkexec 仍要走 polkit 认证——在会话里表现为 `kms server died or never started` 或卡在 `waiting for server to connect`。因此 `host/base/desktop.nix` 里：

- `programs.gpu-screen-recorder.enable = true` 由原生 NixOS 模块自动为 `gsr-kms-server` 创建 `cap_sys_admin+ep` wrapper（helper 自带特权，不需要 pkexec、不需要认证）
- `security.polkit.enablePkexecWrapper = true` 保留作为系统 `pkexec` setuid 兜底

排查命令：`getcap /run/wrappers/bin/gsr-kms-server`、直接跑 `gpu-screen-recorder -w <monitor> -f <fps> -o /tmp/t.mp4` 看 gsr 日志。

### 窗口管理

| 按键 | 功能 |
|------|------|
| `Super + Q` | 关闭窗口 |
| `Super + V` | 浮动 / 平铺切换 |
| `Super + F` | 全屏切换 |
| `Super + P` | 伪平铺（在布局槽内保持指定尺寸） |

### 焦点与工作区

鼠标移过窗口不会自动切换焦点（`input.follow_mouse = 0`），可点击窗口或使用快捷键切换。

| 按键 | 功能 |
|------|------|
| `Super + H/J/K/L` | 焦点向左/下/上/右（Vim 式） |
| `Super + ←/→/↑/↓` | 切换焦点 |
| `Super + 1–0` | 切换到工作区 1–10 |
| `Super + ]` / `Super + [` | 下一个 / 上一个工作区（与 `Super + 滚轮` 方向一致） |
| `Super + G` / `Super + Tab` | 打开 / 关闭 ScrollOverview 工作区总览 |
| `Super + S` | 切换特殊工作区（scratchpad） |
| `Super + Shift + S` | 移动窗口到特殊工作区 |

### 窗口移动 / 缩放 / 交换

| 按键 | 功能 |
|------|------|
| `Super + Ctrl + ←/→/↑/↓` 或 `Super + Ctrl + H/J/K/L` | 调整窗口大小（Vim 键位一一对应：h 左 / j 下 / k 上 / l 右） |
| `Super + Ctrl + 0–9` | 调整窗口大小为 10% 增量预设（1920×1200 逻辑像素） |
| `Super + Shift + ←/→/↑/↓` 或 `Super + Shift + H/J/K/L` | 移动窗口（Vim 键位一一对应） |
| `Super + Alt + ←/→/↑/↓` 或 `Super + Alt + H/J/K/L` | 交换窗口位置（Vim 键位一一对应） |
| `Super + Shift + 1–0` | 窗口移到工作区 1–10 |

### 退出

| 按键 | 功能 |
|------|------|
| `Super + Shift + M` | 退出 Hyprland |

### 媒体 & 亮度

| 按键 | 功能 |
|------|------|
| 音量 +/- | 调整 2% |
| 静音 | 切换静音 |
| 麦克风静音 | 切换麦克风 |
| `Fn + F5` / `XF86TouchpadToggle` | 切换触控板 |
| 亮度 +/- | 调整亮度 |

### 鼠标操作

| 操作 | 功能 |
|------|------|
| `Super + 滚轮` | 切换工作区 |
| `Super + 左键拖拽` | 拖动窗口 |
| `Super + 右键拖拽` | 调整窗口大小 |

---

## 触控板手势

| 手势 | 功能 |
|------|------|
| 四指上下滑动 | ScrollOverview 工作区总览 |
| 三指上下滑动 | 切换工作区 |
| 三指左右滑动 | 平滑滚动列 |

---

## 启动时自动运行

1. **fcitx5** — 输入法
2. **桌面 Shell** — 默认 Noctalia，切换后由 Caelestia 接管顶栏/面板
3. **HVE Watchdog** — Noctalia 主题热加载守护进程

---

## 常用工作流

### 打开应用 -> 排列窗口

```
Super + Space   # 启动器搜索应用
Super + Shift + ←/→  # 调整窗口位置（或 Super + Shift + H/L）
Super + Ctrl + ←/→   # 调整窗口大小（或 Super + Ctrl + H/L）
```

### 多工作区管理

```
Super + 2       # 跳到工作区 2
Super + Shift + 3  # 把当前窗口移到工作区 3
Super + 鼠标滚轮   # 快速浏览工作区
```

### 小窗 / 浮动

Token Monitor 按应用标识 `token-monitor` 保留尺寸记忆，不强制浮动，
也不改写或抑制应用的最大化行为。浮动宽高由 `persistent_size` 在当前会话中保留；
滚动平铺会在收回时记住列宽比例，重开并获得焦点时恢复，配置重载后重置。
多窗平铺高度仍由布局决定；单窗沿用上面的 75% 居中策略，不重建原来的同列组合。
启用应用的“仅托盘显示”后，失焦收回由应用负责；点击其他窗口或通过快捷键
切换焦点可能触发收回，单纯移过鼠标不会切换焦点。登录自启见 [Token Monitor](../dev/token-monitor.md)。

```
Super + V       # 切换浮动（计算器、弹窗等）
Super + S       # 临时收纳到 scratchpad
Super + S       # 再按一次唤出
```

### 截图工作流

```
Print           # 全屏截图，自动存文件 + 进剪贴板
Shift + Print   # 区域截图 → Swappy 标注 → 存文件 + 剪贴板
```

---

## 主题

边框由 Matugen 随壁纸动态配色；生成前使用静态回退颜色。Noctalia 切主题不影响合成器边框。

当前主题：**NixOS 默认壁纸 / Matugen 动态配色**

Fcitx5 候选窗使用上游 `both-blur` 主题；`decoration.blur.input_methods = true` 让 Hyprland 接受其原生模糊请求。

Foot 背景不透明度为 `alpha = 0.55`，并启用客户端 `blur` 请求；Hyprland 的全局窗口不透明度为聚焦 `0.88`、失焦 `0.82`，背景模糊使用 `size = 15`、`passes = 4`，`popups_ignorealpha = 0.6` 以忽略 CSD 菜单外圈半透明阴影；微信右键菜单与子弹窗（`wechat-popups` 规则）额外关闭模糊、阴影、边框与半透明。同时通过 `~/.config/uwsm/env-hyprland` 与 Hyprland `env` 设置 `GDK_WAYLAND_DISABLE=ext_background_effect_manager_v1`，避免 GTK 4.24+ 应用（如 Papers、Foliate、gThumb）因协议提交空模糊区域而只透明不模糊，并仅限于 Hyprland 会话生效。调整终端透明度时修改 Foot 的 `alpha`，详见 [Foot 透明度与模糊](shell.md#foot-透明度与模糊)。

---

## 故障排查

先记录提示出现的时间和触发动作，再按组件查日志；不要先重载，以免丢失现场。

```bash
# 当前配置解析错误；空输出不代表运行时 Lua 回调一定正常
hyprctl configerrors

# 先查日志开关：true 表示禁用了日志
hyprctl getoption debug:disable_logs

# 日志已启用时持续查看；Ctrl+C 只停止查看
hyprctl rollinglog -f

# 当前实例的日志文件（在 Hyprland 会话终端运行）
tail -n 100 "$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/hyprland.log"

# 启动、退出和服务状态相关日志
journalctl --user -b -u wayland-wm@hyprland.desktop.service -n 80 --no-pager

# 顶栏/启动器等 Shell 问题；Caelestia 改为 caelestia.service
journalctl --user -b -u noctalia.service --since "5 minutes ago" --no-pager

# 桌面崩溃后，核对报告时间是否对应本次故障
ls -lt ~/.cache/hyprland/hyprlandCrashReport*
coredumpctl list --since today
```

`--user` 指用户服务，`-b` 指本次开机，`-u` 选择服务，`-n` 限制行数。日志按“时间 → 组件 → 第一条相关错误 → 后续是否恢复”阅读；单条 `WARN` 或 `ERR` 不一定意味着崩溃。离线解析、配置加载和事件触发后的运行检查是不同层次。

Hyprland 0.57 默认 `debug.disable_logs = true`，关闭文件和滚动日志；运行时 Lua 错误仍会弹出约 5 秒的内置通知，不加入配置解析错误列表。需要持续取证时，在 Nix 的 Hyprland settings 中临时设置 `debug.disable_logs = false`，由用户应用后再复现，结束后恢复。禁用期间的错误无法从日志补回，先截图或记下提示文字。

当前已恢复默认：`home/de/hyprland.nix` 中临时开启的 `debug` 块已删除（0.57 默认 `disable_logs`/`disable_time` 均为 true）。实测全量 DEBUG 会以约 47–70 MiB/天（活动高峰 100+ MiB/天）写入 `$XDG_RUNTIME_DIR/hypr/<instance>/hyprland.log`，即 tmpfs 内存，且该目录无轮转、无上限、无清理，只随实例切换或重启回收。锁定的 0.57.1 源码只在配置重载事件中刷新日志器开关，因此不能仅凭 `hyprctl eval` 后的选项值认定日志已启停，应检查日志是否实际增长。

例如 `Runtime error in lua: hl.timer callback: …scrolling-policy.lua:109: …scrolling-policy.lua:26: table index is nil`：定时回调在运行时失败，109 行是转报错误的位置，26 行才是具体失败操作。2026-11-04 的原因是 Hyprland 0.57 对命名/特殊工作区返回 `workspace.id = nil`；滚动策略改用带命名空间的 `addressable_name` 计数，保留 scratchpad 的单窗伪平铺策略。数字、命名、特殊和失效工作区已覆盖回归测试；应用后仍需实际触发开关/移动窗口验收。

### WUJIE14XA 触控板 Fn 键

WUJIE14XA 的 `Fn + F5` 应进入 `XF86TouchpadToggle`。Hyprland 通过 HM 生成的 `toggle-touchpad` 脚本切换实际设备 `uniw0001:00-093a:0255-touchpad`；脚本只保存当前用户会话的启用状态，不读写 EC。`atkbd` 日志中的 `e078` 未作为未知键映射，避免误伤其他 Fn 键。

### 亮度调到最高反而变黑

AMD 核显（Radeon 780M）内核 6.15+ 的 custom brightness curve 在顶端溢出、100% 亮度变全黑。已在 `host/base/boot.nix` 用内核参数 `amdgpu.dcdebugmask=0x40000` 禁用该曲线修复（需 reboot。为何不升内核见 `memory/cards/mechrevo-amd-backlight-curve.md`）。若重现，验证：

```
cat /sys/module/amdgpu/parameters/dcdebugmask   # 应为 262144
```

## 相关链接

- [Noctalia](noctalia.md) — 顶栏/控制中心/应用启动器，快捷键与 Hyprland 绑定
- [Shell 环境](shell.md) — `Super + W` 启动的 foot 终端配置
- [深色模式架构](darkmode.md) — Darkman 模式状态；合成器边框由 Matugen 运行时覆盖静态回退色
- [ScrollOverview](https://github.com/yayuuu/hyprland-scroll-overview) — Hyprland 工作区总览插件
- [Memory: ScrollOverview 的 Nix 接入](../../memory/cards/hyprland-scrolloverview-plugin.md) — 版本匹配与显式加载原因
- [Memory: AMD 背光曲线溢出](../../memory/cards/mechrevo-amd-backlight-curve.md) — 100% 亮度变黑的内核参数修复
- [Memory: WUJIE14XA Fn 输入链路](../../memory/cards/mechrevo-wujie14xa-fn-input.md) — 触控板 Fn 的 Hyprland 用户态处理
- [Memory: Hyprland 模糊 / AMD 780M](../../memory/cards/hyprland-056-blur-amd.md) — 模糊在 AMD 核显失效的处理
- [Memory: cat-cursors 资产随包入库](../../memory/cards/cat-cursors-vendored-assets.md) — 上游仅 bilibili 分发、第三方移植已失效，故官方 zip 入库并在构建期裁剪
- [wiki 首页](../README.md)
