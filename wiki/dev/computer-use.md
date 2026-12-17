---
title: 桌面 Computer Use
category: 开发与工具
tags: [computer-use, hyprland, wayland, mcp, ai]
updated: 2026-12-17
---

# 桌面 Computer Use（agent-sh + hypruse）

给 agent 操作本机原生应用的两套驱动，按场景分工；网页与 Electron 仍走 playwright-cdp。

## 两个包

| 包 | 上游 | 用途 |
|---|---|---|
| `computer-use-linux` | agent-sh/computer-use-linux 0.7.72（预编译二进制） | 通用 Linux 桌面：AT-SPI 语义树、窗口/屏幕截图、点击输入、动作后校验 |
| `hypruse` | IlyasKhallouki/hypruse 0.16.1（PyPI，hatchling） | Hyprland 专用：工作区/窗口树、grim 截图、虚拟指针；支持独立 workspace 后台操作 |

`computer-use-linux` 由 `home/dev/ai.nix` 安装，并通过 `COMPUTER_USE_LINUX_BIN`
指向 Nix 产物，Pi 扩展不会去 GitHub 下载二进制。

## Pi 侧

- `pi install npm:@agent-sh/computer-use-linux`：注册 `computer_use_linux_tools` 加载器；
  默认只开只读工具（doctor / list_windows / focused_window / get_app_state / get_tree_page）。
- `~/.pi/agent/mcp.json` 的 `hypruse`：`exposure: codemode`、`HYPRUSE_READONLY=1`，
  工具经 `mcp__hypruse__*` 调用。

## 分工

- 默认用 computer-use-linux。
- 需要不打断当前焦点、后台 workspace，或只查 Hyprland 工作区时用 hypruse。
- 同一任务只启用一个驱动。

## 前置条件（已具备）

- AT-SPI：`host/base/desktop.nix` 已启用 `services.gnome.at-spi2-core`，并把 a11y
  总线拉进 `default.target`。
- Wayland 文本输入：`pkgs.wtype`。
- 指针：`/dev/uinput` 由 logind uaccess 给当前用户 ACL（`getfacl` 可见
  `user:lishangshui:rw-`），因此不需要加入 `uinput` 组。
- Hyprland portal 的 RemoteDesktop 指针/键盘接口不可用，两套驱动都走 uinput 或
  虚拟指针；hypruse 的 `doctor` 显示 virtual-pointer 正常。

## 验证

```bash
computer-use-linux doctor | jq .readiness
computer-use-linux windows | jq '.backend'
hypruse doctor
pi mcp list          # 期望 hypruse: connected, 7 tools
```

## 应用后

需要 `sudo nixos-rebuild switch --flake .` 才生效；`COMPUTER_USE_LINUX_BIN` 要新会话
才进入环境。

## 排查

- `windows` 返回空：确认在 Hyprland 会话内，且 `hyprctl clients -j` 正常。
- 截图失败：portal 需要授权；`doctor` 的 `screenshot_capture_status` 只是“未验证”，
  以实际 `screenshot` 输出为准。
- 点击无效：确认 `/dev/uinput` 可写，或看 hypruse `doctor` 的 pointer 一项。

## 浏览器：专用 agent profile

`~/.local/share/chrome-agent` 是 playwright-cdp 与 OpenCLI 共用的 Chrome profile，
与日常工作 profile 隔离：

- 启动：`~/.pi/agent/tools/chrome-agent`（端口 9223）；窗口由
  `home/de/hyprland.nix` 的 `chrome-agent-hidden` 规则放到隐藏工作区 99
- 自定义 profile 下 Chrome 不写 `DevToolsActivePort`，启动脚本查询 `/json/version`
  后在 profile 根目录补写一份，playwright 包装器按 `CHROME_USER_DATA_DIR` 读取
- playwright-cdp：`~/.pi/agent/mcp.json` 的 `CHROME_USER_DATA_DIR` 指向该目录
- OpenCLI：`opencli profile use agent` 选中该 profile
- 扩展由 `/etc/opt/chrome/policies/managed/opencli.json` 强制安装；Chrome 137+ 已移除
  `--load-extension`，新 profile 无法再用启动参数加载扩展
- 首次需在该 profile 内登录小红书/X 等站点，之后 OpenCLI 的读取命令才可用
