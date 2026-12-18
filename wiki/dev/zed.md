---
title: Zed 编辑器
category: 开发
tags: [zed, editor, home-manager, lsp, dev]
updated: 2026-12-18
---

# Zed 编辑器

Zed 由 Home Manager 原生模块 `programs.zed-editor` 声明式安装，模块见 `home/dev/zed.nix`，随 `home/dev/default.nix` 导入；`home/base.nix` 同时被主桌面和 NextKDE 引用，因此两套桌面共用同一个 Zed 版本。

## 怎么装

`home/dev/zed.nix` 只打开模块，不写用户配置：

```nix
{ ... }:
{
  programs.zed-editor.enable = true;
}
```

要点：

- 包来自基础包集 `pkgs`（`pkgs.zed-editor`），版本随 `flake.lock` 锁定；升级走 flake 输入更新，不使用应用内更新或官方安装脚本。
- 没有声明 `userSettings`、`userKeymaps`、`userTasks`、`userDebug`、`extensions`。`mutableUserSettings` 等选项保持默认 `true`，空配置不会生成只读文件，`~/.config/zed/` 由应用自己读写。
- `defaultEditor` 保持默认关闭，系统 `EDITOR` / `VISUAL` 仍是 `nvim`（见 `host/base/desktop.nix`）；需要从终端用 Zed 时显式运行 `zeditor`。
- 桌面项、图标和 `zeditor` CLI 由包提供，应用菜单中显示为 Zed。

后续若要声明式管理设置或扩展，在 `home/dev/zed.nix` 增加 `userSettings` / `extensions` 即可；Home Manager 会把静态键合并进 `settings.json`（保留应用改写的动态键），也可切换 `mutableUserSettings = false` 让设置整体只读。

## 包变体与扩展

默认用 `pkgs.zed-editor`。Zed 的扩展可能下载预编译二进制，若某个扩展因缺少系统库启动失败，可改用 FHS 包装变体：

```nix
programs.zed-editor.package = pkgs.zed-editor.fhs;
```

该变体在 `buildFHSEnv` 环境中启动，能直接使用扩展自带的预编译产物，代价是启动路径更长。切换后按下面的验证命令重新 dry-build。

## 语言服务器

Zed 内置语言支持（Rust、TS、JSON 等）可直接使用；仓库不通过 Zed 下载 LSP，而是复用 `home/dev/tools.nix` 的用户 profile：`nixd`、`rust-analyzer`、`gopls`、`pyright`、`clangd`、`bash-language-server`、`lua-language-server`、`typescript-language-server`、`vscode-json-languageserver`、`yaml-language-server`、`taplo`。Zed 从 `PATH` 解析这些命令，与 Neovim、DSH-X 共用同一批二进制，版本全部随 flake 锁定。新增语言时先在 `home/dev/tools.nix` 提供服务器，再在 Zed 设置里指向它。

## 主题与明暗

Zed 的主题和明暗跟随应用内设置，不接入 Darkman/Matugen 分发链：`home/theme/` 不为 Zed 生成色板，也没有 Zed 缓存目录。系统深浅切换不会改动 Zed 配色，需要时在 Zed 中自行选择主题；这与 VS Code 的处理方式一致。

## 组件关系

```mermaid
graph LR
F["flake.nix"] --> B["home/base.nix"]
B --> D["home/dev/default.nix"]
D --> Z["home/dev/zed.nix"]
D --> T["home/dev/tools.nix"]
D --> V["home/dev/vscode.nix"]
F --> S["host/base/desktop.nix"]
```

- Flake 层：`flake.nix` 提供锁定的 `nixpkgs` 与 Home Manager。
- Home Manager 层：`home/dev/zed.nix` 只启用 `programs.zed-editor`，`home/dev/tools.nix` 提供 LSP 与工具链。
- 系统层：`host/base/desktop.nix` 提供 `EDITOR`、字体和 Keyring，影响终端集成与凭据存储。

## 验证与应用

```bash
nix-instantiate --parse home/dev/zed.nix
nixos-rebuild dry-build --flake .
sudo nixos-rebuild switch --flake .   # 由用户手动执行
```

新增模块时若文件尚未入库，先运行 `python3 scripts/flake-candidate.py home/dev/zed.nix`，只在输出的临时候选目录使用 `path:.` 验证，不为验证暂存文件。rebuild 后可从应用菜单启动 Zed，或运行 `zeditor` 检查首启与语言服务器识别。

## 故障排查

| 现象 | 排查 |
|------|------|
| 应用菜单没有 Zed | 确认 `home/dev/zed.nix` 已被 `home/dev/default.nix` 导入且 rebuild 已应用 |
| 扩展启动报缺少共享库 | 改用 `pkgs.zed-editor.fhs` 变体后重新 dry-build |
| 语言服务器未识别 | 在 Zed 的 language server 日志确认命令名；核对 `home/dev/tools.nix` 是否提供该命令并已在当前 `PATH` |
| 设置改动被覆盖 | 检查 `home/dev/zed.nix` 是否新增了声明式 `userSettings`；一旦声明就会与手动改动合并 |
| 终端里 `zeditor` 打不开文件 | 确认会话 `PATH` 含 Home Manager profile，且 `EDITOR` 仍按预期指向 `nvim` |

## 相关链接

- [Neovim](nvim.md) — 默认终端编辑器与 LSP 配置
- [VS Code](vscode.md) — 另一套声明式安装的编辑器
- [深色模式与动态配色](../desktop/darkmode.md) — Darkman/Matugen 分发范围
- [wiki 首页](../README.md)
