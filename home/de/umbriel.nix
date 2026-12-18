{
  ...
}:

{
  # Umbriel（Noctalia 自家 wlroots 合成器）用户配置。
  # 会话本体由 host/de/sessions.nix 的 programs.umbriel 提供；这里只管配置内容。
  # 键位 / 规则从 home/de/niri.nix 迁移而来，改键位时两处保持一致。
  # 校验：umbriel config validate（schema：umbriel config schema）。
  xdg.configFile."umbriel/config.toml".text = ''
    # 由 myNixOSConfig 生成，不要直接编辑（改 home/de/umbriel.nix）。

    [general]
    xwayland = true

    # ===== Output =====
    # 2K 屏 2560x1600 @ scale 1.5（与 Hyprland/niri 一致）
    [output.eDP-1]
    scale = 1.5

    # ===== Input =====
    [input.keyboard]
    layout = "us"
    options = "caps:escape"

    [input.touchpad]
    tap = true
    natural_scroll = true

    # ===== Appearance =====
    # 圆角对齐 Hyprland rounding=15 / niri geometry-corner-radius 15。
    [appearance]
    corner_radius = 15
    border_width = 2
    prefer_no_csd = true

    # 模糊半径沿用上游起始配置的精简值；passes 3 与 niri 默认一致。
    [appearance.blur]
    radius = 3
    passes = 3

    # 静态回退配色沿用 niri 的 focus-ring / border 值，运行时由 Noctalia 主题主导。
    [colors.border]
    focused = "#4badbaFF"
    unfocused = "#505050FF"

    # ===== Layout =====
    [layout]
    gap = 5
    extent_presets = [0.33, 0.5, 0.67, 0.81, 0.96]

    [layout.scrolling]
    default_extent_fraction = 0.667

    # ===== Window rules =====
    # 全局半透明，未聚焦再低一点（niri: 0.88 / 0.82）。
    [[window_rule]]
    opacity = 0.88

    [[window_rule]]
    match.is_focused = false
    opacity = 0.82

    # 常用窗口实时（非缓存壁纸）模糊 —— 对应 niri 的 xray false + blur true。
    [[window_rule]]
    match.app_id = "^(foot|obsidian)$"
    blur = true
    blur_optimized = false

    # 新浮动窗口居中，与 niri 的 open-floating 对齐。
    [[window_rule]]
    match.app_id = "^org[.]kde[.]polkit-kde-authentication-agent-1$"
    default_floating = true
    opacity = 0.96

    # DigUp 只让紧凑搜索面板浮动；主结果窗口保持平铺。
    [[window_rule]]
    match.title = "^DigUp Search$"
    default_floating = true
    default_focused = true
    opacity = 1.0
    corner_radius = 0
    border_width = 0
    outer_border_width = 0
    shadow = false

    # Umbriel 自带的设置 / 分享 / 快捷键面板。
    [[window_rule]]
    match.app_id = "^dev.noctalia.Noctalia$"
    default_floating = true
    default_floating_size_px = { width = 1020, height = 900 }

    [[window_rule]]
    match.app_id = "^dev.noctalia.UmbrielSharePicker$"
    default_floating = true
    default_floating_size_px = { width = 800, height = 600 }

    [[window_rule]]
    match.app_id = "^dev.noctalia.UmbrielShortcuts$"
    default_floating = true
    default_floating_size_px = { width = 940, height = 640 }

    [[window_rule]]
    match.title = "^(Picture-in-Picture|Picture in picture)$"
    default_floating = true
    default_maximize = false
    default_position = { x = 20, y = 20, anchor = "bottom_right" }

    # ===== Layer rules =====
    # Noctalia bar/dock/panel/osd 走客户端提交的模糊区域；bar 与桌面组件留在
    # 缓存壁纸模糊上，覆盖层则反转，保证打开面板时模糊的是实时内容。
    [[layer_rule]]
    match.namespace = '^noctalia-(bar-[^"]+|notification|dock|panel|attached-panel|osd|desktop-widget-[^"]*)$'
    blur = true
    blur_ignore_alpha = 0.4
    blur_popups = true

    [[layer_rule]]
    match.namespace = '^noctalia-(notification|dock|panel|attached-panel|osd)$'
    blur_optimized = false

    # ===== Keybinds =====
    # 定义 [keybinds] 会整体替换内置键位表，因此这里列出全部需要的绑定。
    # hjkl 与方向键成对，语义对齐 niri / Hyprland。
    [keybinds]

    # 启动应用
    "Mod+W" = "spawn foot"
    "Mod+E" = "spawn strata"
    "Mod+B" = "spawn google-chrome"
    "Mod+N" = "spawn foot -e nvim"
    "Mod+O" = "spawn obsidian"

    # Shell 公共动作（经 shell-switcher 分发，Noctalia / Caelestia 通用）
    "Mod+Shift+Space" = { action = "spawn digup-shell --toggle", repeat = false }
    "Mod+Space" = "spawn desktop-shell-action launcher"
    "Mod+C" = "spawn desktop-shell-action clipboard"
    "Mod+Shift+C" = "spawn desktop-shell-action clipboard-delete"
    "Mod+Shift+P" = "spawn desktop-shell-action control"
    "Mod+Comma" = "spawn desktop-shell-action settings"
    "Mod+Shift+Escape" = { action = "spawn desktop-shell-action lock", repeat = false }
    "Mod+Shift+D" = "spawn darkman toggle"

    # Caelestia 独有面板
    "Mod+D" = "spawn desktop-shell-action dashboard"
    "Mod+A" = "spawn desktop-shell-action sidebar"
    "Mod+Shift+Q" = "spawn desktop-shell-action session"
    "Mod+Shift+W" = "spawn desktop-shell-action showall"

    # 总览
    "Mod+Tab" = { action = "overview-toggle", repeat = false }
    "Mod+G" = { action = "overview-toggle", repeat = false }

    # 截图：走 shell 动作（Noctalia 区域截图 / Caelestia 截图工具）
    "Print" = "spawn desktop-shell-action screenshot"
    "Shift+Print" = "spawn desktop-shell-action screenshot"

    # 媒体 / 亮度
    "XF86AudioRaiseVolume" = { action = "spawn wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 2%+", allow_when_locked = true }
    "XF86AudioLowerVolume" = { action = "spawn wpctl set-volume @DEFAULT_AUDIO_SINK@ 2%-", allow_when_locked = true }
    "XF86AudioMute" = { action = "spawn wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle", allow_when_locked = true }
    "XF86AudioMicMute" = { action = "spawn wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle", allow_when_locked = true }
    "XF86AudioPlay" = "spawn desktop-shell-action media-playpause"
    "XF86AudioPause" = "spawn desktop-shell-action media-playpause"
    "XF86AudioNext" = "spawn desktop-shell-action media-next"
    "XF86AudioPrev" = "spawn desktop-shell-action media-prev"
    "XF86AudioStop" = "spawn desktop-shell-action media-stop"
    "XF86MonBrightnessUp" = { action = "spawn desktop-shell-action brightness-up", allow_when_locked = true }
    "XF86MonBrightnessDown" = { action = "spawn desktop-shell-action brightness-down", allow_when_locked = true }

    # 窗口管理
    "Mod+Q" = { action = "window-close", repeat = false }
    "Mod+F" = { action = "window-toggle-fullscreen", repeat = false }
    "Mod+Shift+F" = { action = "window-toggle-maximize", repeat = false }
    "Mod+V" = { action = "window-toggle-floating", repeat = false }
    "Mod+Shift+M" = { action = "session-quit", repeat = false }
    "Mod+Escape" = { action = "session-quit", repeat = false }
    "Mod+Ctrl+Shift+W" = { action = "column-toggle-tabbed", repeat = false }

    # 聚焦
    "Mod+Left" = "window-focus-left"
    "Mod+Right" = "window-focus-right"
    "Mod+Up" = "window-focus-up"
    "Mod+Down" = "window-focus-down"
    "Mod+H" = "window-focus-left"
    "Mod+J" = "window-focus-down"
    "Mod+K" = "window-focus-up"
    "Mod+L" = "window-focus-right"
    "Mod+Home" = "column-focus-first"
    "Mod+End" = "column-focus-last"

    # 列结构：方向版用 Shift+括号，与 niri 的 consume-or-expel 一致。
    "Mod+Shift+BracketLeft" = "window-consume-or-expel-left"
    "Mod+Shift+BracketRight" = "window-consume-or-expel-right"
    "Mod+Ctrl+Comma" = "window-consume-left"
    "Mod+Period" = "window-consume-or-expel-right"

    # 移动
    "Mod+Shift+Left" = "column-move-left"
    "Mod+Shift+Right" = "column-move-right"
    "Mod+Shift+Up" = "window-move-up"
    "Mod+Shift+Down" = "window-move-down"
    "Mod+Shift+H" = "column-move-left"
    "Mod+Shift+J" = "window-move-down"
    "Mod+Shift+K" = "window-move-up"
    "Mod+Shift+L" = "column-move-right"

    # 交换
    "Mod+Alt+Left" = "window-swap-left"
    "Mod+Alt+Right" = "window-swap-right"
    "Mod+Alt+Up" = "window-swap-up"
    "Mod+Alt+Down" = "window-swap-down"
    "Mod+Alt+H" = "window-swap-left"
    "Mod+Alt+J" = "window-swap-down"
    "Mod+Alt+K" = "window-swap-up"
    "Mod+Alt+L" = "window-swap-right"

    # 尺寸（按输出比例微调）
    "Mod+Ctrl+Left" = "window-modify-primary-extent -0.05"
    "Mod+Ctrl+Right" = "window-modify-primary-extent +0.05"
    "Mod+Ctrl+Up" = "window-modify-secondary-extent -0.05"
    "Mod+Ctrl+Down" = "window-modify-secondary-extent +0.05"
    "Mod+Ctrl+H" = "window-modify-primary-extent -0.05"
    "Mod+Ctrl+L" = "window-modify-primary-extent +0.05"
    "Mod+Ctrl+K" = "window-modify-secondary-extent -0.05"
    "Mod+Ctrl+J" = "window-modify-secondary-extent +0.05"

    # 工作区（当前输出的动态索引）
    "Mod+1" = "workspace-switch --index 1"
    "Mod+2" = "workspace-switch --index 2"
    "Mod+3" = "workspace-switch --index 3"
    "Mod+4" = "workspace-switch --index 4"
    "Mod+5" = "workspace-switch --index 5"
    "Mod+6" = "workspace-switch --index 6"
    "Mod+7" = "workspace-switch --index 7"
    "Mod+8" = "workspace-switch --index 8"
    "Mod+9" = "workspace-switch --index 9"
    "Mod+0" = "workspace-switch --index 10"

    "Mod+Shift+1" = "window-move-to-workspace --index 1"
    "Mod+Shift+2" = "window-move-to-workspace --index 2"
    "Mod+Shift+3" = "window-move-to-workspace --index 3"
    "Mod+Shift+4" = "window-move-to-workspace --index 4"
    "Mod+Shift+5" = "window-move-to-workspace --index 5"
    "Mod+Shift+6" = "window-move-to-workspace --index 6"
    "Mod+Shift+7" = "window-move-to-workspace --index 7"
    "Mod+Shift+8" = "window-move-to-workspace --index 8"
    "Mod+Shift+9" = "window-move-to-workspace --index 9"
    "Mod+Shift+0" = "window-move-to-workspace --index 10"

    # 宽度档位（niri 的 10%..100%）
    "Mod+Ctrl+1" = "window-set-primary-extent 0.1"
    "Mod+Ctrl+2" = "window-set-primary-extent 0.2"
    "Mod+Ctrl+3" = "window-set-primary-extent 0.3"
    "Mod+Ctrl+4" = "window-set-primary-extent 0.4"
    "Mod+Ctrl+5" = "window-set-primary-extent 0.5"
    "Mod+Ctrl+6" = "window-set-primary-extent 0.6"
    "Mod+Ctrl+7" = "window-set-primary-extent 0.7"
    "Mod+Ctrl+8" = "window-set-primary-extent 0.8"
    "Mod+Ctrl+9" = "window-set-primary-extent 0.9"
    "Mod+Ctrl+0" = "window-set-primary-extent 1.0"

    # 滚轮 / 方括号切工作区
    "Mod+WheelUp" = "workspace-previous"
    "Mod+WheelDown" = "workspace-next"
    "Mod+BracketLeft" = "workspace-previous"
    "Mod+BracketRight" = "workspace-next"

    # 尺寸微调
    "Mod+R" = "window-cycle-primary-extent"
    "Mod+Minus" = "window-modify-primary-extent -0.1"
    "Mod+Equal" = "window-modify-primary-extent +0.1"
    "Mod+Shift+Minus" = "window-modify-secondary-extent -0.1"
    "Mod+Shift+Equal" = "window-modify-secondary-extent +0.1"
    "Mod+Ctrl+Shift+R" = "window-cycle-secondary-extent"

    # 居中 / 铺满
    "Mod+Ctrl+C" = "column-center"
    "Mod+Ctrl+F" = "window-set-primary-extent 1.0"

    # 键位速查（等效 niri 的 show-hotkey-overlay）
    "Mod+Shift+Slash" = { action = "cheatsheet-toggle", repeat = false }

    # ===== Hot corners =====
    # niri 侧没有热区，保持一致关闭。
    [hot_corners.top_left]
    enabled = false
  '';
}
