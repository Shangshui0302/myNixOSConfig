---
title: Umbriel
category: desktop
tags: [wm, wayland, umbriel, noctalia, wlroots]
updated: 2026-12-18
---

# Umbriel 指南

Umbriel 是 Noctalia 团队自研的 Wayland 合成器（C++ / wlroots + 自家 scenefx 分支），与 Hyprland、niri 平级并存，作为**第三个会话**试用：greetd 菜单里多出 `Umbriel`，niri 仍是原生滚动平铺主力，Hyprland 继续走 UWSM。

它的卖点是一套配置里同时具备 scrolling / dwindle / master / stacking 四种布局、tab groups、scratchpad、浮动工作区与标题栏、spread overview，以及可插拔的 GLSL effects（`share/umbriel/effects/`，可按 `[include]` 引入后按名字启用）。

## 启动与会话入口

```bash
# greetd 登录菜单选 Umbriel；手动启动等价于
start-umbriel

# 退出会话（会在 compositor 内确认）
umbriel msg session-quit
```

会话由 `host/de/sessions.nix` 的 `programs.umbriel.enable = true` 注册：nixpkgs 模块负责 `services.displayManager.sessionPackages`（desktop 文件 `DesktopNames=Umbriel`）、`systemd.packages`（`umbriel.service` + `umbriel-session.target`，`BindsTo=graphical-session.target`）与 `xdg-desktop-portal-umbriel`。因为走 `graphical-session.target`，`shell-switcher-boot`（`WantedBy=graphical-session.target`）会照常把上次选的 shell 拉起来，Noctalia 不需要在 `[general] autostart` 里重复声明。

## 配置

用户配置由 Home Manager 生成到 `~/.config/umbriel/config.toml`，源文件 `home/de/umbriel.nix`；TOML 里的内容整体是一个 Nix 字符串，改完必须重新 `home-manager switch` 才落盘（Umbriel 只会热载文件，不会热载 Nix）。

内容是从 `home/de/niri.nix` 迁移过来的：

| 维度 | niri | Umbriel |
|------|------|---------|
| 输出 | `output "eDP-1" { scale 1.5 }` | `[output.eDP-1] scale = 1.5` |
| 输入 | `input { keyboard { xkb { layout/options } } }` | `[input.keyboard] layout/options`、`[input.touchpad] tap/natural_scroll` |
| 间距 | `layout { gaps 5 }` | `[layout] gap = 5` |
| 圆角/透明 | `geometry-corner-radius 15`、`opacity 0.88/0.82` | `[appearance] corner_radius = 15` + `[[window_rule]] opacity` |
| 实时模糊 | `window-rule { background-effect { xray false; blur true } }` | `[[window_rule]] blur = true; blur_optimized = false` |
| Shell 层模糊 | `layer-rule { background-effect { xray false } }` | `[[layer_rule]] blur = true; blur_popups = true`（+ 覆盖层 `blur_optimized = false`） |
| 键位 | `binds { Mod+… { action; } }` | `[keybinds] "Mod+…" = "action"` |

键位沿用同一套语义（焦点 / 移动 / 交换 / 缩放四组 HJKL ↔ 方向键，`[`/`]` 切工作区，锁屏 `Mod+Shift+Escape`，控制中心 `Mod+Shift+P`，会话 `Mod+Shift+Q`），只在具体动作名上按 Umbriel 命名：`focus-column-left` → `window-focus-left`、`consume-or-expel-window-left` → `window-consume-or-expel-left`、`set-window-width "50%"` → `window-set-primary-extent 0.5`。

注意 **`[keybinds]` 是整体替换语义**：只要写了这个表，内置键位全部失效，必须把要用的绑定都列出来。

## 与 niri 的已知差异

- 没有内置截图动作：`Print` / `Shift+Print` 走 `desktop-shell-action screenshot`（Noctalia 区域截图 / Caelestia 截图工具），niri 的 `screenshot-path` 模板在本会话不适用。
- 没有 `spawn-sh`：只能 `spawn <命令> <参数…>`，需要 shell 语义时自己包一层脚本。
- 没有 `show-hotkey-overlay`：用 `cheatsheet-toggle`（`Mod+Shift+Slash`）。
- 版本落后一档：锁定 nixpkgs 的 `umbriel` 是 **1.0.0**，上游已到 1.1.0；升级要等 nixpkgs 推进或另加输入。
- nixpkgs 只提供 NixOS 模块，**没有 Home Manager 模块**，所以配置走 `xdg.configFile`（上游 flake 自带 HM 模块，但没必要为它引入 input）。

## 校验与排错

```bash
# 配置语法 / 未知动作（不需要启动会话）
umbriel config validate
umbriel config validate -c ~/.config/umbriel/config.toml
umbriel config schema          # 列出全部可用键与默认值
umbriel config schema --json

# 运行时
umbriel outputs                # 显示器名与模式
umbriel layers                 # 活动 layer namespace（核对 Noctalia 规则）
umbriel msg config-reload      # 改文件后热载
```

退出码非 0 表示诊断里有 error；未知 action 只报 warning 并忽略该绑定，但会同时打印 `configuration invalid`。排查「键位没生效」先跑一遍 `config validate`。

## 待实机验证

- Noctalia 面板在 Umbriel 下的模糊/圆角表现（规则已按上游起始配置对齐，未在真会话里确认）。
- `xdg.portal.config` 目前没有 `umbriel` 条目，屏幕共享/截图走 portal 包的 `UseIn` 默认值；若 Noctalia 的截图或共享异常，再补 `xdg.portal.config.umbriel`。
- fcitx5 输入法（Umbriel 自带 `input-method-unstable-v2` 协议资源）、HDR/VRR、howdy 在会话内的行为。
