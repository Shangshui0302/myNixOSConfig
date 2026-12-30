---
title: 办公软件套件
category: 生产力
tags: [office, libreoffice, onlyoffice, wps, fonts, cjk, zotero]
updated: 2026-12-29
---

# 办公软件套件

办公应用由用户层模块 `home/productivity/office.nix` 安装，配合系统层的字体、输入法、打印服务，构成完整的中文办公环境。本文说明装了什么、CJK 字体怎么落地、以及打印 / PDF 导出与协作的用法。

## 装了什么

`home/productivity/office.nix` 通过 `home.packages` 安装：

- **LibreOffice Stable** — 文档 / 表格 / 演示，全能主力
- **ONLYOFFICE Desktop Editors**（`onlyoffice-desktopeditors` 10.0.0）— 微软 Office 格式兼容优先的办公套件，AGPL 3.0，仅 x86_64-linux
- **WPS Office 中国版**（`wpsoffice-cn` 12.1.2.30327）— 金山国内个人版，闭源 unfree，中文界面，国内模板/云功能齐全，对中文排版和国内文档格式兼容最好。（国际版为 `wpsoffice`，wps.com 源，界面英文。）
- **笔记 / Markdown**：Obsidian、Typora、Ghostwriter
- **文献管理**：Zotero（`local-deriv/zotero-bin.nix` 重打包的官方 Linux 二进制包）
- **文档与电子书阅读器**：Papers（PDF/DjVu）、Foliate（EPUB/MOBI/AZW3/FB2）

办公套件保留 LibreOffice 作为主力，ONLYOFFICE 与 WPS 作为候选替代品并存试用。

**默认打开方式**（2026-12-28）：办公文档（docx/xlsx/pptx/doc/xls/ppt/ODF/RTF）声明式默认用 **ONLYOFFICE** 打开，在系统级 `host/base/desktop.nix` 的 `xdg.mime.defaultApplications` 中配置（生成 `/etc/xdg/mimeapps.list`）。项目既有架构刻意**不用** HM 的 `xdg.mimeApps` 整份接管 `mimeapps.list`（避免锁成只读），办公关联跟随该系统级配置。WPS 的 `custom-wps-office.xml` 会为同一扩展名注册与标准类型同权重的私有 MIME 类型，导致 Strata 可能绕过标准关联。

`local-deriv/wps-guarded.nix` 用 `symlinkJoin` 复用原包，仅从包装层移除该 XML 和所有启动器的 `MimeType` 声明（含 PDF 和 WPS 专有格式）。可用 `nix build .#wps-guarded` 单独构建。菜单和命令行都经 Bubblewrap 启动，对 XDG 配置中的 `mimeapps.list`（缺失时创建空文件）、数据目录中的 `mime/` 和 `applications/` 做只读绑定。普通文档仍可写。仅限制这些路径的直接写入，未隔离网络或会话总线。直接运行原包、已启动的旧进程不受限制。

Hyprland 开启 `force_zero_scaling`，WPS 试用 `WPS_FORCED_DPI=120`，niri 和 Plasma 保持原设置。完全退出 WPS 后可用 `WPS_FORCED_DPI=144 wps` 试调，实机确认菜单和工具栏大小。恢复原始行为可移除包装脚本内设置 DPI 的条件块。

Home Manager 仅将内容与已核对的 24 条 WPS 规则完全一致的 `~/.local/share/mime/packages/Override.xml` 移到 `~/.local/share/mime/Override.xml.wps-backup` 并刷新缓存。恢复时需先停用该迁移，再将备份移回原位并运行 `update-mime-database ~/.local/share/mime`。

## ONLYOFFICE 已知问题与处理

`home/productivity/office.nix` 中的 `onlyoffice-customized` 通过 `buildFHSEnv (passthru.args // { ... })` 重建包，声明式修复以下两个问题（2026-12-28 诊断确认）。

### Qt 文件对话框/提示框中文方框

**根因**：ONLYOFFICE 自带 Qt5 的 freetype 版本较旧，扫描宿主机新版思源字体（SourceHanSans 2.005）时报告 `offending font` 并中止整个 fontconfig 初始化，导致 Qt 文件选择器/提示框取不到任何中文字体。文档编辑区使用自带扫描器（`AllFonts.js`），不受影响——所以文档中文正常、对话框中文方框。

**Evidence**：在相同容器环境内用宿主机 fontconfig 2.17.1 扫描，2252 字体全部正常、零报错；仅 ONLYOFFICE 自带 Qt 栈报错。

**修复**：为 FHS 容器生成独立的 fontconfig 配置（`ooFontsConf`），只扫描 `~/.local/share/fonts/MS` 下旧版 freetype 能正确解析的静态中文字体（宋体/雅黑/黑体/楷体/仿宋），排除 `/nix/store` 中的思源等有问题字体，通过 `extraBwrapArgs` 注入 `FONTCONFIG_FILE`。验证：自定义配置下中文字体齐全（含中文名称）、零 `offending font` 报错。

### 窗口周围一圈模糊边距

**根因**：ONLYOFFICE 10.0 无原生 Wayland 支持（nixpkgs 包强制 `QT_QPA_PLATFORM=xcb` 走 XWayland）。XWayland 下窗口内容小于窗口表面，周围出现模糊边距（upstream [DesktopEditors#2518](https://github.com/ONLYOFFICE/DesktopEditors/issues/2518)），最大化时消失。叠加 1.5 分数缩放（XWayland 不支持）更明显。

**修复**：`extraInstallCommands` 中向 desktop 文件的 Exec 添加官方参数 `--system-title-bar`，使用系统标题栏替代自绘标题栏。根治需等上游原生 Wayland 支持（issues #561、#1259）。

## Zotero 文献管理

手动应用配置后，在应用启动器搜索 **Zotero**，或在终端运行：

```bash
zotero
```

两个桌面变体共用此应用。`local-deriv/zotero-bin.nix` 直接拉取官方 Linux 预编译包（当前固定为 Zotero 10.0.11），通过 `autoPatchelfHook` 与 `wrapGAppsHook3` 重打包，并在 flake 暴露 `packages.x86_64-linux.zotero-bin`：

- 独立构建检查：`nix build .#zotero-bin --no-link -L`。
- 选择官方二进制重打包而非 nixpkgs 源码包：上游 `pkgs.zotero` 依赖 unfree 且标记 EOL 的 `firefox-esr-140-bin-unwrapped`（`hydraPlatforms = []`），官方缓存不会构建它及其内部 npm 子包，导致每次升级都要本机编译；切到本地二进制包后同时移除了 `host/base/nix.nix` 中的 `permittedInsecurePackages` 例外。
- 自更新不适用：Nix store 只读，应用内自动更新无效；升级时更新 `local-deriv/zotero-bin.nix` 的 `version` 与 `hash` 后重建。
- 安全提示：官方二进制包内部仍自带 Zotero 绑定的 Gecko 运行时，更新节奏随 Zotero 上游发布。

## 分层结构

系统层（`host/`）铺基础设施，用户层（`home/`）装应用：

```mermaid
graph TB
subgraph "系统层(host)"
S1["desktop.nix<br/>输入法/字体/桌面"]
S2["services.nix<br/>CUPS/电源/蓝牙等"]
S3["locale.nix<br/>时区/区域设置"]
end
subgraph "用户层(home)"
U1["productivity/default.nix<br/>导入办公模块"]
U2["productivity/office.nix<br/>安装办公套件"]
U3["home/theme/base.nix<br/>fontconfig规则"]
end
U1 --> U2
U2 --> U3
S1 --> U3
S2 --> U2
S3 --> U2
```

## CJK 字体怎么落地

中文显示是办公场景的关键，字体来自三处：

- **系统开源字体**（`host/base/desktop.nix`）：WQY、Noto CJK、思源宋体/黑体、方正系列、Emoji、多种等宽字体。
- **MS 授权字体**：`home/theme/base.nix` 里有一段 activation 脚本，每次 rebuild 把 `/persist/Fonts/` 下的 `.ttf`/`.ttc` 复制到 `~/.local/share/fonts/MS/` 并刷新 `fc-cache`，避免首次部署缺字。
- **fontconfig 替换链**（`home/theme/base.nix`）：实现"原生优先、开源回退"，让 Office 中英文混排更自然。

```mermaid
flowchart TD
Start(["rebuild"]) --> Copy["复制 /persist/Fonts/* 到 ~/.local/share/fonts/MS/"]
Copy --> Cache["运行 fc-cache 刷新字体缓存"]
Cache --> Rule["加载 fontconfig 规则(原生优先/开源回退)"]
Rule --> End(["应用生效"])
```

## 输入法与本地化

- **Fcitx5 + Rime**（`host/base/input-method.nix`）：GTK/Qt/X11/Wayland 多环境兼容，Office 中文输入体验一致。
- **区域设置**（`host/base/locale.nix`）：时区 Asia/Shanghai，语言 zh_CN.UTF-8，数字 / 日期 / 排序符合中文习惯。

## 打印与 PDF 导出

- 系统层 `host/base/services.nix` 启用 CUPS，为 LibreOffice 提供打印能力。
- LibreOffice 支持"导出为 PDF"，底层依赖系统字体与渲染管线，中文排版正确的前提是字体回退链生效。
- 批量转换用无头模式命令行，例如脚本化 `docx → pdf`：

```bash
libreoffice --headless --convert-to pdf --outdir out/ *.docx
```

## 协作

- OneDrive 已在环境中启用，可做文档云端同步；重要文档放 OneDrive 目录，利用版本历史与共享链接。
- 在线协作平台（腾讯文档、飞书、Google Docs）通过系统浏览器访问，与本地 OneDrive 形成本地-云端工作流。

## 故障排查

| 现象 | 排查 |
|------|------|
| 中文字形缺失 | 确认 `/persist/Fonts/` 有授权字体，rebuild 已复制到 `~/.local/share/fonts/MS/` |
| 打印失败 / PDF 乱码 | 确认 CUPS 已启用、打印机已添加；检查中文字体回退链 |
| Office 内输入法不可用 | 确认 Fcitx5 环境变量已设，GTK/Qt 输入模块启用 |
| 首次部署找不到字体 | 重新 rebuild，让 activation 复制字体并刷新缓存 |
| 找不到 Zotero 或命令不存在 | 确认已手动应用包含 Zotero 的配置，再重新打开应用启动器；可用 `nix build .#zotero-bin --no-link -L` 单独检查产物 |
| Zotero 内自更新无效 | Nix store 只读，应用内自更新不适用；升级改 `local-deriv/zotero-bin.nix` 的版本与哈希后重建 |

## 相关链接

- [wiki 首页](../README.md)
- [约束与惯例](../constraints.md) — 字体包归属 `local-deriv`、模块去重规则
- [Nix 手工打包](../dev/nix-packaging.md) — 本地派生、哈希更新与验证流程
- [fcitx5-vertical-candidates](../../memory/cards/fcitx5-vertical-candidates.md) — Fcitx5 输入法相关决策
