---
title: Token Monitor
category: dev
tags: [ai, token-monitor, autostart]
updated: 2026-12-28
---

# Token Monitor

Token Monitor 是宿主机 Nix 包（`local-deriv/token-monitor.nix`，官方 AppImage 经
`appimageTools.wrapType2` 封装），向 Noctalia 插件提供额度和使用情况。
应用、desktop 入口和登录自启由 Nix / Home Manager 管理；Hyprland 的窗口尺寸规则
仍属于桌面配置。

2026-12-28 从 arch Distrobox 容器迁移到宿主：容器重建会清空手工安装的包，
而原来的导出、自启链路都是手工的，重建后必断。迁移时版本保持 0.114.0
（与容器内已验证版本一致），数据格式不跨版本。

## 登录自启

HM 在 `~/.config/autostart/token-monitor.desktop` 链接包内 desktop 入口，
Hyprland 的 UWSM 与原生 niri-session 按 XDG autostart 执行。
desktop 的启动行为：

```ini
Exec=token-monitor --ozone-platform=wayland %U
Icon=token-monitor
```

应用的账号、Hub 密钥和窗口设置保存在宿主 `~/.config/Token Monitor/`。

若在托盘菜单中主动退出，可在桌面启动器搜索 **Token Monitor** 重新启动。
切换 Noctalia 与 Caelestia 不会重新执行图形登录自启。

迁移归档：旧的断链自启、退役 Nix 条目（Hidden=true）和容器内用户级 desktop
副本已移到 `~/.local/state/token-monitor-migration/20261228-host-migration/`；
容器内旧配置目录 `~/distrobox/arch/.config/Token Monitor/` 保留作备份，
确认宿主运行稳定后可手动删除。

## 托盘与窗口尺寸

在 Token Monitor 中启用 **显示托盘图标** 和 **仅托盘显示（Tray-only mode）**。
仅托盘模式会在应用启动后隐藏窗口，保留托盘和 Hub。

1. 点击 Token Monitor 托盘图标，打开弹窗。
2. 切换到其他窗口，Token Monitor 失焦后隐藏回托盘。
3. 再次点击图标，重新显示窗口。

Hyprland 为 `token-monitor` 保留两种尺寸记忆，不强制浮动，
也不改写或抑制应用的最大化行为：

- 原生 Wayland 浮动窗口：`persistent_size` 保留调整后的宽高。
- 滚动平铺窗口：收回托盘时记录列宽比例，重新打开并获得焦点时恢复。
  高度继续由布局和同列窗口分配；重新打开不会重建原来的同列组合。

平铺记忆保存的是布局列宽比例，避免把布局自动调整后的屏幕宽度记成用户尺寸。
单个平铺窗口按 [Hyprland 滚动布局策略](../desktop/hyprland.md#滚动布局-scrolling-layout)
默认居中显示；回到单窗状态或重载配置时恢复默认尺寸，已有的列宽记忆机制仍用于适用的多列情形。
失焦隐藏继续由 Token Monitor 的仅托盘模式负责。
浮动记忆保留在当前 Hyprland 会话中；平铺记忆保留至配置重载或注销。
重新启动桌面后的尺寸恢复仍取决于应用自身的保存行为。

当前 Hyprland 通过点击或快捷键切换焦点，鼠标移过其他窗口不会转移焦点。
应用设置页等需要持续交互时，保持焦点在弹窗内；点击其他窗口可能触发收回。

## Noctalia 连接

Token Monitor 中选择 **Settings → Sync method → Host hub on this device**。
应用的 **Local only** 模式不提供插件需要的 HTTP Hub。

- 本机 Hub：`http://127.0.0.1:17321`。
- 数据接口：只读 `/api/stats` 和 `/api/history`，请求需带
  `Authorization: Bearer <hostSecret>`（hostSecret 在凭据文件内）。
- 凭据位置：宿主 `~/.config/Token Monitor/credentials.json`。
- Noctalia 插件自动发现顺序：先查宿主标准路径（`$XDG_CONFIG_HOME/Token Monitor/`
  与 `~/.config/Token Monitor/credentials.json`），再扫 `~/distrobox/*/`
  下的容器副本；也可在高级设置中手工指定凭据文件。宿主路径优先，
  迁移后插件配置无需改动。

## 升级

上游只发 AppImage，且发版频繁（2026-12 月平均每 1–2 天一个版本）。升级只改
`local-deriv/token-monitor.nix` 的 `version` 与 `hash`，步骤见
[Nix 手工打包](nix-packaging.md#token-monitor)。升级前备份
`~/.config/Token Monitor/`，升级后做一次启动冒烟（Hub 监听 + 带凭据的
`/api/stats` 返回 200）。

## 检查与故障排查

```bash
nix build .#token-monitor -L --no-link --print-out-paths  # 包独立构建
ss -ltnp '( sport = :17321 )'                             # Hub 是否监听
readlink ~/.config/autostart/token-monitor.desktop        # 自启入口
```

| 现象 | 排查 |
| --- | --- |
| 启动器找不到应用 | 确认已 switch 到包含 `token-monitor` 的 configuration；包自带 `share/applications/token-monitor.desktop` |
| 启动器显示通用齿轮 | 检查包内 `share/icons/hicolor/1024x1024/apps/token-monitor.png` |
| 登录后没有托盘图标 | 确认自启链接有效，检查桌面会话的自启日志 |
| 点击图标后很快消失 | 检查焦点是否转到其他窗口；仅托盘模式会在失焦时隐藏 |
| 额度停止更新 | 确认应用仍运行、Host hub 已启用，再使用插件的 Test connection |
| 启动提示 profile 正在使用 | 上次未正常退出留下的 `Singleton*` 锁；确认进程已退出后删除 `~/.config/Token Monitor/Singleton*` |
| 平铺时没有恢复原尺寸 | 确认已应用并重载新配置；调整列宽后收回再打开。单窗回到默认 75% 居中尺寸，多窗高度仍由布局分配 |

## 相关链接

- [Distrobox](distrobox.md)
- [Hyprland](../desktop/hyprland.md)
- [Noctalia](../desktop/noctalia.md)
- [Nix 手工打包](nix-packaging.md#token-monitor)
- [Token Monitor 上游](https://github.com/Javis603/token-monitor)
- [迁移决策卡](../../memory/cards/token-monitor-host-package.md)
