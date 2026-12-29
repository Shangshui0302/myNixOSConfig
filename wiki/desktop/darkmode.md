---
title: 深色模式与动态配色
category: desktop
tags: [darkmode, darkman, matugen, gtk, qt, portal, btop, yazi, mpv, modernz, zellij, nvim, obsidian, vscode, strata]
updated: 2026-12-29
---

# 深色模式与动态配色

主桌面由 **Darkman** 保存唯一的深浅色状态；它同时提供 XDG Settings portal，并按成都坐标的日出日落自动调度。Mihomo 不参与定位：Darkman 使用固定坐标，不读取代理出口 IP。主桌面的 Home Manager 通过 `services.darkman.scripts` 安装 `darkman/10-theme-apply`，和 `~/.local/bin/theme-apply` 指向同一可执行文件。`services.darkman.package = null`，不另装包或声明 HM 用户服务；Settings portal 仍由系统配置提供。

```
darkman set/toggle
  ├─ XDG Settings portal → GTK4 双配色媒体查询、Firefox、浏览器、portal-aware 应用
  └─ theme-apply
      ├─ 壁纸变化：Matugen 一次生成深浅双套产物并写入按内容寻址的缓存
      ├─ 模式变化：从缓存激活 Caelestia、Hyprland/niri，并选择 WhiteSur Qt 明暗主题
      ├─ btop 固定使用深色主题并发送 SIGUSR2 热重载
      ├─ Yazi 固定使用深色底并更新 Matugen flavor
      ├─ mpv ModernZ 固定使用深色 Material 3 OSC 配色
      ├─ Zellij 更新当前模式的 Matugen KDL 主题并利用文件监视热加载
      ├─ Neovim 发布当前模式的 Lua 调色板（重启或 :MatugenReload 生效）
      ├─ dconf color-scheme + GTK3 当前主题名
      ├─ Fcitx5 深浅主题（壁纸变化才重启，模式变化优先 reload）
      └─ Noctalia 当前模式
```

## 桌面变体的分发边界

主桌面继续使用 Darkman → 壁纸取色 → Matugen → `theme-apply`，缓存为 `~/.cache/wallpaper-colors/`。NextKDE 使用 KDE/KOS 壁纸取色 → `kdeglobals` 原始强调色与实际窗口底色 → systemd 文件触发 → `kos-colors` 按需调用 Matugen，缓存为 `~/.cache/kos-colors/`；两个变体不同时运行各自的分发服务。

`kos-colors.path` 由已有的 systemd 监测 `~/.config/kdeglobals`，变化时运行一次 `kos-colors.service`；登录也同步一次。没有额外的常驻监听进程，不轮询壁纸，不依赖 Python D-Bus 模块。读取 `[General] AccentColor`，避免将 Portal 返回的选中背景色再次取色；未设置自定义强调色时回退到当前配色的选中背景。同步器拿到缓存锁后才读取 `kdeglobals`，晚拿锁的请求不会把先前读到的旧色写回来。强调色、模板未变且两套产物齐全时，单独切换深浅模式复用色板；模板产物或 Fcitx 静态资源缺失、为空时，下次同步重建两套。输出完整后原子切换指针，只保留当前一代，不生成备份；配置尚未完整或渲染失败时保留已有输出，下一次变化或手动运行时重试。

Home Manager 激活预演（`DRY_RUN`）不执行这两条链的主题写入步骤：不初始化 Darkman、GTK、Kvantum 或 Waypaper，不替换 Fcitx5 主题目录，也不调用 `theme-apply` 或 `kos-colors`。`theme-activation` 检查在临时 HOME 运行这些步骤，不代表整次 HM 激活或真实桌面已验证。

主 DE 和 NextKDE 的 btop、Zellij、Yazi 分别使用 `matugen`、`matugen`、`matugen-runtime`。

NextKDE 分发 Fcitx5、Neovim、Zellij、btop、Yazi、mpv；后三者保持固定深色底色。应用现有配色入口由 Home Manager 指向本变体的缓存，切回主配置时恢复主分发链。Fcitx5 使用独立的 `mellow-kde` / `mellow-kde-dark` 目录，保留半透明并以 `EnableBlur=True` 请求合成器模糊，具体效果由 KOS/KWin 决定，主桌面的 `mellow-matugen` 不被改写。切换只更新 ClassicUI 的主题选择键，保留字体、候选排列及其他字段。

KDE 分发仅选择 WhiteSur 的 Qt 明暗主题，不重着色 Qt 资源；GTK、Dolphin、KDE 配色、图标、装饰和 KOS 面板仍由 KDE/KOS 管理。Matugen 由强调色派生完整语义色板，派生出的 primary 不承诺与 KDE 强调色逐值相同。VS Code、Obsidian 和 Foot 均不新增配色分发。

KDE 必须启用“从当前壁纸获取强调色”。KOS 换壁纸后会将取色结果交给 Plasma，Plasma 保存新配色后触发分发；如果两张壁纸的强调色相同，则不重复渲染。NextKDE 登录后可检查 `systemctl --user status kos-colors.path`；正常应为等待状态，`kos-colors.service` 单次完成后显示 inactive 是正常的。日志用 `journalctl --user -u kos-colors.service -n 40`，手动同步运行 `kos-colors`。Neovim 可用 `:MatugenReload` 重读；Yazi、mpv 通常需要重新打开，已有 Zellij 会话若未刷新可重新连接。

## 切换模式

| 操作 | 命令/快捷键 |
|------|-------------|
| 切换深浅色 | `darkman toggle` 或 `Super + Shift + D` |
| 强制深色 | `darkman set dark` |
| 强制浅色 | `darkman set light` |
| 查看当前模式 | `darkman get` |

Darkman 自带“Toggle darkman”桌面入口，可从任意启动器调用。主桌面用同名 `darkman.desktop` 保留原来的 `darkman toggle` 行为，并启用本地生成的 🌇 512/256 hicolor 图标；已检查的上游分支和标签未提供现成图标，所以这是本地美术资产，不是上游官方图标。Noctalia 不再提供 DarkMode 开关；它只显示并跟随 Darkman 已选择的模式。

## 自动调度

Darkman 使用成都的固定坐标计算日出和日落：

```text
latitude:  30.57
longitude: 104.07
```

因此自动切换不依赖 Geoclue、Wi-Fi 定位或外部 IP 定位，也不会因为 Mihomo 的代理节点在其他地区而误判位置。需要临时手动切换时仍可使用 `darkman set dark|light`；下一次日出或日落会恢复自动节奏。

检查 Darkman 是否已按当前配置运行：

```bash
darkman check
journalctl --user -u darkman -b
```

## GTK 与 Qt

- **GTK4**：`Material-Gnome-Matugen/gtk-4.0/colors.css` 始终同时包含浅色和深色变量，用 `@media (prefers-color-scheme: dark)` 选择。GTK4 收到 portal 模式事件时不再依赖 Matugen 写文件的先后顺序，因此不会读取上一轮颜色而反向。
- **GTK3**：同时维护 `Material-Gnome-Matugen` 和 `Material-Gnome-Matugen-Dark` 两个完整主题。Matugen 先渲染两套颜色，再由 `theme-apply` 写入当前 `gtk-theme`。主桌面文件选择器改由 Strata Portal 提供，不再为文件选择器重启 GTK Portal。
- **Qt 与 Dolphin**：两个桌面共用 WhiteSur 的 Kvantum 明暗主题和 KDE 色板；主桌面由 `qtct` 提供 Qt5/Qt6 平台主题，Darkman 经 `theme-apply` 选择 `WhiteSur` 或 `WhiteSurDark`，并为 Dolphin 选择对应色板。NextKDE 保持 Plasma 平台和 KDE 色源，由 `kos-colors` 根据 KDE 模式选择相同的 Kvantum 主题。Qt 资源使用 WhiteSur 原始配色，不随壁纸重新着色；已运行的 Qt 应用可能需要重新启动才能采用新模式。
- **Kvantum 资源与状态**：Home Manager 将 WhiteSur 明暗资源安装到 `~/.local/share/Kvantum/WhiteSur/`，锁定的 Qt5/Qt6 Kvantum 从 XDG 数据目录发现主题；`~/.config/Kvantum/kvantum.kvconfig` 只由运行时脚本选择明暗，保留可写状态。不启用 HM 的静态 `qt.kvantum` 配置模块，避免再次激活时报 `would be clobbered`；无需删除当前选择文件或设置全局备份后缀。
- **认证窗口 / KDE**：使用官方 `polkit-kde-agent-1`，Qt/Kirigami 外观沿用现有 qtct/Kvantum 与 WhiteSur 深浅配置，服务单独取消优先级更高的 `QT_STYLE_OVERRIDE`，并设置 `QT_QUICK_CONTROLS_STYLE=org.kde.desktop`，使用 KDE 的 Qt Quick 控件样式而非把 Kvantum 当作 QML 模块；不再生成 hyprtoolkit 专属主题，也不通过重启认证代理切换颜色。窗口尺寸由上游布局决定，Hyprland/niri 负责浮动规则。切换后的外观和深浅色表现需人工验收。
- **btop**：`programs.btop` 使用 `matugen` 主题名；由于 Foot 终端背景固定为深色，`theme-apply` 始终将 Matugen 的深色语义色板复制到 `~/.config/btop/themes/matugen.theme`，浅色模式也不切换 btop 背景。每次 `theme-apply` 都发送 `SIGUSR2` 让运行中的 btop 重读文件，只有壁纸变化才会改变重点色。
- **Yazi**：`programs.yazi` 的 dark flavor 指向 `matugen-runtime`。由于 Foot 终端背景固定为深色，`theme-apply` 始终使用 Matugen 的深色语义色板，生成并复制到 `~/.config/yazi/flavors/matugen-runtime.yazi/flavor.toml`；浅色模式不改变 Yazi 背景。Yazi 26.9.1 虽支持 `app:theme`，但当前分发链不猜测外部实例 ID，运行中的实例需重新启动后读取新 flavor。
- **mpv / ModernZ**：`home/leisure/player.nix` 关闭默认 OSC，安装 ModernZ Lua、Material 图标字体和中文 locale。Matugen 为 light/dark 各生成一份 ModernZ 配置，但 `theme-apply` 始终复制 dark 变体到 `~/.config/mpv/script-opts/modernz.conf`，把 `primary`、`surface_container`、`on_surface` 和 `outline_variant` 分别用于重点色、控件底色、文字/图标和边框；布局使用 ModernZ 的 `mini` 与 `small` 进度条。mpv 进程通常需要重新打开才能读取新配置。
- **Strata**：本地源码构建的 GTK4 文件管理器（见 [文件管理器与归档工具](../productivity/files.md)）。它用自绘主题：`src/style.css` 只引用自己的 `@theme_*` 变量、零处引用系统 GTK/Adwaita 命名色，所以系统 GTK 主题决定不了它的配色。Matugen 通过 `home/theme/matugen/strata-theme.toml.tpl` 生成 `~/.config/strata/themes/matugen.toml`（文件名 stem 即主题 id），`theme-apply` 每次按当前模式复制 light 或 dark 变体，并把 `~/.config/strata/settings.toml` 的顶层 `theme`/`mode` 重写为 `matugen`/`theme`（文件不存在时创建最小文件；内容已一致则不写；畸形文件放弃改写并记 `settings-assert-failed`）。该文件由 Strata 全量重写，所以 UI 里换主题会在下次 apply 被改回。Strata 只在启动时扫描主题目录、不监听文件变化，所以换壁纸或深浅切换后需要重开 Strata；语法高亮色不写进模板，由 Strata 自己从 accent/text 推导（本机 scheme-content + saturation 常把 secondary/tertiary 收敛到 primary，显式写反而更差）。
- **Zellij**：`programs.zellij` 使用固定主题名 `matugen`；`theme-apply` 按当前 Darkman 模式，将缓存中的 `light/zellij/theme.kdl` 或 `dark/zellij/theme.kdl` 原子复制到 `~/.config/zellij/themes/matugen.kdl`。Zellij 0.45.1 支持从 `CONFIG_DIR/themes` 加载主题并监视主题文件，运行中的会话通常可以直接刷新；若实例未刷新，重新连接会话即可。这里不依赖终端上报的 CSI 2031 色彩状态，因为 Darkman 才是主桌面的唯一模式源。
- **Neovim**：默认加载独立深色主题 `matugen`（`home/dev/nvim/colors/matugen.lua`），读取 `~/.cache/matugen/nvim-colors.lua` 为语法、UI、Snacks dashboard 和状态栏提供重点色；由于 Foot 终端背景固定为深色，`theme-apply` 与 NextKDE `kos-colors` 始终发布 Matugen 的深色色板，浅色模式不切换为浅色字。壁纸变化后重启 Neovim，或在运行中的实例执行 `:MatugenReload`。
- **Foot**：由 `home/de/foot.nix` 定义固定深色配色，不随壁纸变化。
- **Fcitx5**：系统级 ClassicUI 配置是回退值；Home Manager 上游模块安装 `both-blur` 两套 Mellow 静态资源并管理 Matugen 模板，`theme-apply` 为用户目录生成两套完整 `theme.conf` 和 `highlight.svg`。两套 `theme.conf` 必须完整；另一个文件 `classicui.conf` 只更新三个全局主题键。主桌面首次创建时默认竖排，已有文件中的横排、字体和其他偏好保留。壁纸素材变化时重启 Fcitx5，单纯模式切换优先使用 `fcitx5-remote --check -r`。

Obsidian 和 VS Code 已取消 Matugen 专属色板的生成、缓存校验及分发。2026-10-29 已单独清理本机的 VS Code Matugen 扩展、色板及两者的历史生成缓存；Obsidian 的 `Matugen Palette.css`、旧版 `matugen.css` 和对应片段启用项也已移除。应用自选主题和其它插件保留。同日已按用户要求删除此次清理的临时备份，不保留持续备份机制。

部分拥有自绘主题的应用可能忽略系统 GTK/Qt 调色板，这是应用本身的限制。

## 壁纸缓存与快速切换

`theme-apply` 将壁纸文件内容的 SHA-256、Matugen 版本、模板配置和缓存格式组合成缓存键，产物存放在 `~/.cache/wallpaper-colors/cache/<key>/`。每次壁纸变化只在缓存未命中时运行 Matugen；一次运行会生成 btop、Yazi 和 Neovim 深色主题/色板、ModernZ light/dark OSC 配置（mpv 固定复制 dark）、Zellij 深浅两套主题，以及 light/dark 两套合成器、Fcitx 和 Strata 产物。

缓存完整时，普通 `darkman toggle` 使用 `current-key`，不读取或分析壁纸，也不会触发 Matugen；缓存内的必需文件缺失或为空则重新渲染。显式换壁纸时，日志会记录 `cache=hit source=wallpaper` 或 `cache=miss`；回到已有壁纸不会重新取色。每次应用都核对 Noctalia 的 palette：目标文件丢失时从缓存补回，内容相同则不重写，因而正常切模式不会额外触发文件监听。模式变化仍发送 `theme-mode-set`，并在 Papirus 重着色前优先更新 Noctalia、Hyprland 等可见消费者。`copy_atomic` 和 Fcitx 配置会先比较内容，避免模式切换无意义地重写相同文件；btop 仅在壁纸色板变化时发送刷新信号。Papirus 文件夹颜色记录已应用颜色，并按 Papirus 版本/颜色缓存 GTK `icon-theme.cache`：换色仍需首次生成该颜色的索引，之后只更新链接并恢复约 3 MB 的缓存；目标颜色不变时跳过整个 Papirus 阶段。Papirus 缓存位于 `~/.cache/wallpaper-colors/papirus/`，可安全删除，缺失时自动回退到完整重建。

Home Manager 刷新 GTK 可写主题目录时，与 `theme-apply` 使用同一把锁；激活结束前再应用当前色板。GTK 色板在每次主题应用时核对，内容相同则不重写，因此并发换壁纸或刷新主题目录后不会留下旧色板。

缓存是可丢弃的运行时状态，不属于 Nix 声明；删除 `~/.cache/wallpaper-colors/cache/` 后下一次壁纸应用会自动重建。

## 常用检查

```bash
# 当前 Darkman 状态、深色偏好与 portal 返回值
darkman get
dconf read /org/gnome/desktop/interface/color-scheme
busctl --user call org.freedesktop.portal.Desktop \
  /org/freedesktop/portal/desktop \
  org.freedesktop.portal.Settings ReadOne ss \
  org.freedesktop.appearance color-scheme

# 最近一次壁纸取色产物
stat ~/.themes/Material-Gnome-Matugen/gtk-3.0/colors.css \
  ~/.themes/Material-Gnome-Matugen-Dark/gtk-3.0/colors.css \
  ~/.themes/Material-Gnome-Matugen/gtk-4.0/colors.css \
  ~/.config/btop/themes/matugen.theme \
  ~/.config/yazi/flavors/matugen-runtime.yazi/flavor.toml \
  ~/.config/mpv/script-opts/modernz.conf \
  ~/.config/zellij/themes/matugen.kdl \
  ~/.config/strata/themes/matugen.toml \
  ~/.cache/matugen/nvim-colors.lua \
  ~/.local/share/fcitx5/themes/mellow-matugen/theme.conf \
  ~/.local/share/fcitx5/themes/mellow-matugen-dark/theme.conf \
  ~/.local/share/fcitx5/themes/mellow-matugen/highlight.svg \
  ~/.local/share/fcitx5/themes/mellow-matugen-dark/highlight.svg

# 两套 Fcitx5 配置都必须是完整主题，不能只有颜色字段
grep -nE '^\[Metadata\]|^\[InputPanel/Background\]|^Image=panel\.svg$' \
  ~/.local/share/fcitx5/themes/mellow-matugen{,-dark}/theme.conf

# GTK4 产物应包含运行时深色分支
grep -n 'prefers-color-scheme: dark' \
  ~/.themes/Material-Gnome-Matugen/gtk-4.0/colors.css

# btop 应使用当前 Matugen 主题
rg -n '^theme\[' ~/.config/btop/themes/matugen.theme

# Zellij 应加载当前 Matugen 主题
zellij setup --check
rg -n '^\s*matugen\s*\{' ~/.config/zellij/themes/matugen.kdl

# Strata 应选中 Matugen 生成的主题（id = 文件名 stem），且主题文件是裸表
python3 -c 'import sys,tomllib; s=tomllib.load(sys.stdin.buffer); print(s.get("theme"), s.get("mode"))' < ~/.config/strata/settings.toml  # 预期 matugen theme
rg -n '^name = |^accent = ' ~/.config/strata/themes/matugen.toml

# 查看缓存命中、Matugen、Papirus（含 icon-theme.cache）、Fcitx 与 Noctalia 各阶段耗时
journalctl --user -u darkman -b -o cat | rg 'theme-apply: (cache|stage|complete)'
```

宿主 GTK4 应用应在模式切换时立即跟随；GTK3 是否实时刷新取决于应用是否监听主题名变化。btop 始终重新读取深色主题文件；Yazi 始终读取深色 flavor，切换到新壁纸会更新其重点色；切换到新壁纸也会更新 Fcitx5 重点色并重启输入法；已缓存壁纸只复制现成产物。其他已运行 GTK 应用不保证热载颜色文件，应等旧进程退出后重新打开。Qt 应用同样通常需要重新打开。portal 查询失败时，先检查：

```bash
systemctl --user status darkman xdg-desktop-portal
journalctl --user -u darkman -b
```

若自动切换时间明显不对，确认当前运行的配置包含成都坐标，并检查系统时区；不要根据 Mihomo 当前节点判断 Darkman 的位置。若 portal 后端无法启动，先执行 `systemctl --user restart darkman xdg-desktop-portal`。主桌面文件选择器由 Strata Portal 按需启动；故障时检查 `org.freedesktop.impl.portal.desktop.strata` 的 D-Bus 激活及 `xdg-desktop-portal` 日志，不要运行 Strata 自安装命令覆盖 Nix 配置。

## 相关链接

- [Hyprland](hyprland.md) — 壁纸切换与合成器边框
- [Noctalia](noctalia.md) — 面板 palette
- [VS Code](../dev/vscode.md) — 应用自管主题与明暗检测限制
- [Yazi](../productivity/yazi.md) — Matugen 深色 flavor 与运行时路径
- [Fcitx5](fcitx5.md) — 候选窗深浅主题
- [Darkman 主题状态决策卡](../../memory/cards/darkman-theme-authority.md)
- [Toggle darkman 🌇 图标决策卡](../../memory/cards/darkman-toggle-emoji-icon.md)
- [portal-gtk 故障决策卡](../../memory/cards/portal-gtk-dangling-symlink.md)
- [Matugen 动态取色决策卡](../../memory/cards/matugen-wallpaper-theming.md)
