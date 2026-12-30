---
title: Nix 手工打包
category: 开发与工具
tags: [nix, packaging, local-deriv, development]
updated: 2026-12-29
---
# Nix 手工打包

本仓库用 `local-deriv/` 维护长期保留在本地的包。准备向 nixpkgs 投稿的包转入独立维护工作区，系统只消费已验证的固定提交；以后新增、升级、修复或审查这些包，必须调用 `$nix-packaging` skill；不要直接凭经验写 derivation。

## 目录

- [核心流程](#核心流程)
- [流程新鲜度](#流程新鲜度)
- [开始一次打包](#开始一次打包)
- [进入打包环境](#进入打包环境)
- [选择打包方式](#选择打包方式)
- [Derivation 规范](#derivation-规范)
- [获取和更新哈希](#获取和更新哈希)
- [验证](#验证)
- [本地包与上游包入口](#本地包与上游包入口)
- [已投稿包：Strata](#已投稿包strata)
- [更新已有包](#更新已有包)
- [故障排查](#故障排查)

## 核心流程

```text
查仓库与 nixpkgs
  → 核对锁定接口与最新官方文档
  → 调查上游源码、release、CI 与许可证
  → 提交“问题 → 分析 → 解决”并确认
  → 选择原生 builder 或最小 wrapper
  → 独立构建和检查产物
  → 集成 dry-build
  → 用户手动 switch 并验证运行时
```

构建成功、产物 smoke test、NixOS dry-build 和已部署运行是四种不同状态，报告时必须分开。

## 流程新鲜度

`$nix-packaging` 不是一份冻结的打包口诀。每次执行都必须先记录 `flake.lock` 中的 nixpkgs revision，检查本次使用的 builder/helper 在锁定源码中的真实接口，并与当前官方 Nixpkgs Reference Manual 和 nix.dev 打包教程对照。

锁定源码决定当前仓库能使用什么，最新官方文档用于发现弃用、替代接口和流程变化。若两者不一致，Agent 必须先报告差异与迁移影响，再决定保持兼容或随 flake 升级迁移；不能静默混用。稳定变化确认后，应在同一份受审查的改动中同步 skill、引用资料和本手册并重新验证。

这是一道调用时门禁，不是后台自动更新器。skill 不会自行改写，也不会在无人审查时更新仓库；周期性巡检只有在明确需要后再单独增加。

## 开始一次打包

在 Codex 中明确调用 skill，并给出软件名称或官方地址：

```text
$nix-packaging 打包 <软件名或上游 URL>
```

更新或修复已有包时说明目标：

```text
$nix-packaging 将 modernz-mpv 更新到 0.4.0
$nix-packaging 将 animeko 从 AppImage 迁移到 v6.1.0 源码构建并修复 JCEF 启动
```

skill 会先只读调查并提交方案。非小型改动需要回复“确认”或“进行实施”后才会写文件。

## 进入打包环境

仓库提供锁定到当前 `flake.lock` 的工具环境，不需要把辅助工具永久安装进系统：

```bash
cd ~/myNixOSConfig
nix develop .#packaging
```

其中包含：

| 工具                                   | 用途                                    |
| -------------------------------------- | --------------------------------------- |
| `nix-init`                           | 生成可供人工修正的初始 derivation       |
| `nurl`                               | 根据 URL 生成 fetcher 与哈希            |
| `nix-update`                         | 辅助更新版本和依赖哈希                  |
| `nixfmt`、`statix`、`deadnix`    | 格式化与静态检查                        |
| `readelf`、`patchelf`、`file`    | 诊断预编译 ELF                          |
| `desktop-file-validate`、`fc-scan` | 分别校验 GUI desktop entry 与字体元数据 |

这些工具是加速器，不是真相源。生成结果必须对照上游和当前 nixpkgs 手工复核。

## 选择打包方式

| 上游形态       | 首选方式                                   | 典型检查                               |
| -------------- | ------------------------------------------ | -------------------------------------- |
| 标准源码项目   | 对应语言 builder 或`stdenv.mkDerivation` | 上游构建命令、测试、安装路径           |
| 预编译 ELF     | `autoPatchelfHook` + 最小 wrapper        | ELF interpreter、NEEDED、运行时命令    |
| AppImage       | `appimageTools.wrapType1/2`              | 内置库、desktop、icon、真实可执行名    |
| Electron/ASAR  | nixpkgs Electron 或 Node builder           | desktop、icon、Wayland 和 keyring 参数 |
| 字体/主题/数据 | `stdenvNoCC.mkDerivation`                | 标准输出目录与文件权限                 |
| Hyprland 插件  | `hyprlandPlugins.mkHyprlandPlugin`       | 当前 Hyprland ABI 与`.so` 路径       |

源码能够合理构建时优先源码。AppImage 和预编译二进制用于源码不可用或维护成本明显过高的情况，不是默认捷径。

## Derivation 规范

- 文件名使用 `local-deriv/<pname>.nix`；复杂源码包可沿用 nixpkgs 的 `callPackage` 参数集，简单包再使用 `{ pkgs, ... }:`。
- 消费者优先使用 `pkgs.callPackage`；单点修改使用 `overrideAttrs`，不为一个包创建 overlay。
- 使用 `pname`、`version`、固定 release/tag/commit 和 SRI `hash = "sha256-..."`。
- URL、tag 与文件名里的版本优先引用 `${version}`。
- 构建工具和 setup hooks 放 `nativeBuildInputs`；链接或运行库放 `buildInputs`。
- 运行时通过命令名调用的程序使用 store path 或 wrapper 提供 `PATH`。
- Go 源码包优先使用 `buildGoModule` 并固定 `vendorHash`；仅封装原生发布二进制时标注 `sourceProvenance` 为 `binaryNativeCode`。
- 优先默认 phases 或 `pre/post*`；完整覆盖 phase 时保留 `runHook preX/postX`。
- `meta` 从上游核对 `description`、`homepage`、`license`、`mainProgram`、`platforms`。
- 上游未发布许可证的字体或素材不能标成自由许可证；使用 `licenses.unfree` 并在文档中保留分发风险说明。
- 普通 build phase 禁止联网下载 Cargo、npm 或 Python 依赖。
- GUI 包不能只交付命令，必须处理 desktop entry、图标与 `Exec`。

每个手工包都要在 `flake.nix` 暴露同名构建目标：

```bash
nix build .#<pname>
```

下文默认从仓库根使用 Git flake。若包定义或补丁尚未被跟踪，先生成[只含已跟踪内容与点名新文件的候选目录](../architecture/flake.md#未跟踪文件的候选源码)，在其中验证。不要把整个工作树作为 `path:` 输入，也不要为了让 flake 看见文件而擅自 `git add`。

## 获取和更新哈希

优先使用与 fetcher 匹配的工具：

```bash
nurl <上游 URL>
```

无法直接预取时，把对应哈希暂设为 `pkgs.lib.fakeHash`，运行目标构建，再复制 mismatch 输出中的真实 SRI hash。改变 URL、`rev`、解包方式或依赖锁文件时必须重新计算对应哈希。

Rust 的 `cargoHash`、Go 的 `vendorHash`、npm 的 `npmDepsHash` 等是独立哈希，不能只更新 `src.hash`。

## 验证

先做语法和 flake 求值：

```bash
nix-instantiate --parse local-deriv/<pname>.nix
nix flake check . --no-build
```

再独立构建并保留日志：

```bash
nix build .#<pname> -L --no-link --print-out-paths
nix log .#<pname>
```

根据类型检查输出：CLI 跑安全的 `--version` 或 `--help`；ELF 检查动态依赖；GUI 检查 wrapper、desktop 和 icon；字体用 `fc-scan`；插件确认 `.so`。GUI 与字体包还可运行 `desktop-file-validate "$out/share/applications/<pname>.desktop"` 与 `fc-scan --format '%{family}\n' "$out"/share/fonts/truetype/*.ttf`。不能安全启动的 GUI 或守护进程应记录为“待 switch 后人工验证”。

最后验证系统集成：

```bash
git diff --check
nixos-rebuild dry-build --flake .
```

Codex 不自动应用配置。检查通过后由用户执行：

```bash
cd ~/myNixOSConfig
sudo nixos-rebuild switch --flake .
```

## 本地包与上游包入口

| 包 | 独立构建入口 | 说明 |
| --- | --- | --- |
| ScrollOverview | `nix build .#scrolloverview` | `scrolloverview-src` 暂时固定上游 `a8dcca6`，避开 Hyprland 0.57 的装饰钩子崩溃；无本地 C++ 补丁，使用系统 Hyprland 构建；见 [工作区总览](../desktop/hyprland.md#工作区总览-scrolloverview) |
| Agent Reach | `nix build .#agent-reach` | 固定上游 1.6.2 提交（`3bf3f00`）的 Python 应用，使用方式见 [Agent Reach 与 OpenCLI](agent-reach.md) |
| OpenCLI | `nix build .#opencli` | 使用上游 npm lock 的 2.1.0 包，不在构建时执行用户目录迁移与补全安装 |
| mcporter | `nix build .#mcporter` | 固定 0.18.0（pnpm 构建），接管 nixpkgs 长期滞后的 `0.15.0`；见 [Agent Reach 与 OpenCLI](agent-reach.md) |
| WPS 中国版 | `nix build .#wps-guarded` | `symlinkJoin` 复用 `wpsoffice-cn`，过滤 MIME 注册，Bubblewrap 保护文件关联，见[办公软件套件](../productivity/office.md) |
| Zotero | `nix build .#zotero-bin` | 固定官方 Linux 10.0.11 二进制包，`autoPatchelfHook` + `patchelfUnstable` + `wrapGAppsHook3` 重打包，避开上游因 unfree/EOL 运行时缺少缓存导致的本机编译；见 [办公软件套件](../productivity/office.md#zotero-文献管理) |
| DigUp | `nix build .#digup` | 固定官方 Linux 0.7.0-beta.3 `.deb`，修正动态库路径并保留 Vulkan 后端；见 [DigUp 本地搜索](../productivity/digup.md) |
| DSH-X | `nix build .#dsh-x` | 固定 0.3.0 AppImage，解包并适配 Nix 动态库及 tar 路径，见 [DSH-X](dsh-x.md) |
| DSH-X 专用 Node | `nix build .#dsh-x-node` | 固定官方 Node 24.24.0 及同包 npm/npx，仅供 DSH-X 使用；保留私有模块探测需要的符号，运行时边界见 [DSH-X](dsh-x.md#打包要点) |
| Mnemon | `nix build .#mnemon` | 固定 0.2.15 npm 启动器与 Linux x64 后端，见 [DSH-X](dsh-x.md#配套改动) |
| Computer Use Linux | `nix build .#computer-use-linux` | 固定 0.7.72 预编译二进制（主程序/指示器/COSMIC 助手），只补 glibc；见 [桌面 Computer Use](computer-use.md) |
| Hypruse | `nix build .#hypruse` | 固定 PyPI 0.16.1 sdist，hatchling + mcp，wrapper 补齐 hyprctl/grim/wtype/busctl；见 [桌面 Computer Use](computer-use.md) |
| Mistral Vibe | `nix build .#mistral-vibe` | 直接安装官方 PyPI manylinux 3.2.5 wheel，并补齐独立 harness、observability 与 OTLP 依赖；`autoPatchelfHook` 补原生库，领先 nixpkgs 的源码构建；见 [Mistral Vibe](#mistral-vibe) |
| Vibe Desktop | `nix build .#vibe-desktop` | 官方 1.9.0 AppImage（Electron），`appimageTools.wrapType2` 构建期解包 + FHS 运行，额外补 `libxkbfile`；见 [Mistral Vibe](#mistral-vibe) |
| Token Monitor | `nix build .#token-monitor` | 官方 0.114.0 AppImage（Electron），`appimageTools.wrapType2` 与 Vibe Desktop 同路线；2026-12-28 从 arch 容器迁移到宿主，上游发版频繁需勤跟进；见 [Token Monitor](#token-monitor) |
| WeTypeX | `nix build .#fcitx5-wetypex` | 直接构建 `wetypex` input（`Shangshui0302/fcitx5-wetypex` 独立维护分支）的默认包，`flake.lock` 固定源码；系统中的个人选项在 `host/base/input-method.nix` 通过 `.override` 设置，无本地包定义或补丁，原版引擎由用户初始化，见 [Fcitx5](../desktop/fcitx5.md#wetypex-首次使用) |
| MyGo Music | `nix build .#mygo-music` | 固定官方 0.1.27 Linux tarball：保留本地快速跟进上游的预编译封装；二进制无 cgo，GTK/WebKit/托盘等靠 `dlopen`，由 wrapper 补 `LD_LIBRARY_PATH` 与 `GDK_PIXBUF_MODULE_FILE`；保留官方 1024 图标并生成 512/256 标准尺寸；见 [媒体播放](../leisure/media.md) |
| go-musicfox 图标 | `nix build .#go-musicfox-icon` | `stdenvNoCC` 数据包，直接复用 locked nixpkgs go-musicfox 5.4.0 源码中的官方 `previews/logo.png`，生成 512/256 hicolor 图标并附 LICENSE；HM 桌面项使用 `Icon=musicfox`，见 [媒体播放](../leisure/media.md) |
| Darkman 图标 | `nix build .#darkman-icon` | `stdenvNoCC` 数据包，使用随包入库且已审阅的 Noto Color Emoji 🌇 渲染母版，生成 512/256 hicolor 图标并附 OFL/Apache 许可；已检查的上游分支和标签未提供现成图标，HM 同名桌面项保留原命令并启用 `Icon=darkman`；见 [深色模式](../desktop/darkmode.md#切换模式) |
| Waypaper | `nix build .#waypaper` | 固定上游 2.9 源码构建，接管 nixpkgs 长期滞后的 `2.8`；供主桌面壁纸与 Matugen 管线使用 |
| ani-cli | `nix build .#ani-cli` | 固定上游 v5.2 源码封装，接管 nixpkgs 滞后的 `5.1`（切换到 Miruro 源）；见 [媒体播放](../leisure/media.md) |
| cat-cursors | `nix build .#cat-cursors` | 「普通的鼠标指针」V1.5 修复版官方 Linux XCursor 包随包入库（上游仅 bilibili 动态分发，无固定 URL），默认保留全部六档原生尺寸（24–128，约 369MB，`sizes` 参数可裁剪）；替换 Bibata 作为 `home.pointerCursor`；见 [Hyprland 光标](../desktop/hyprland.md#光标) |
| JLCEDA Pro | `nix build .#lceda-pro` | 固定官方 Linux x64 4.1.140 zip（专有许可证，含 `LCEDA-Distribution-License.txt`），使用 `bsdtar` 避开中文 EULA PDF 的 zip header 编码不一致，复用 nixpkgs `electron_44` 运行 `resources/app` 并用 `autoPatchelfHook` 修补内置 `node_sqlite3.node`，安装 desktop entry、多尺寸图标与 MIME 定义，接入 `home/productivity/cad.nix`；见 [CAD、3D 与电气设计工具](../productivity/cad.md) |

NextKDE 的 `nextkde` 构建入口使用 `local-deriv/nextkde-shell.nix`，去掉控制中心和启动台的最低模糊限制。另提供 `nextkde-platform-whitesur`（复用锁定的平台服务，仅替换 WhiteSur 明暗配色对）、`nextkde-apps`（Qt 日历、待办、计算器与 PIM 服务）、`nextkde-spatial-models`（固定哈希的深度与前景 ONNX 模型）及 `nextkde-qdbus6`（Qt 6 qdbus 的兼容命令名）。仅在 NextKDE 变体集成，详见 [NextKDE 桌面变体](../desktop/nextkde.md)。

### ModernZ (`local-deriv/modernz.nix`)

ModernZ v0.3.3 是 mpv 的 OSC 界面，当前以 `stdenvNoCC` 数据包集成，不在构建阶段联网或编译：

- 上游：固定 GitHub release `Samillion/ModernZ` `v0.3.3`，许可证为 LGPL-2.1-only。
- flake 入口：`nix build .#modernz-mpv`。
- 输出：`share/mpv/scripts/modernz.lua`、`share/mpv/script-opts/modernz-locale.json`、`share/fonts/modernz-icons.ttf` 和许可证文件。
- 消费者：`home/leisure/player.nix` 将脚本、locale 和字体发布到 mpv 配置目录；Matugen 另行生成 ModernZ OSC 配置。

验证包本身和系统集成时分别运行：

```bash
nix-instantiate --parse local-deriv/modernz.nix
nix build .#modernz-mpv -L --no-link --print-out-paths
nixos-rebuild dry-build --flake .
```

KMusic 的源码包入口为 `nix build .#kmusic --no-link`，由 `home/nextkde.nix` 仅在 NextKDE 安装；源码固定，依赖及辅助程序随 Nix 包提供。

### Mistral Vibe

上游不发布独立 Linux 二进制：GitHub release 没有 asset，`mistral.ai/vibe/install.sh` 只是用 `uv tool install` 从 PyPI 装预编译 wheel。所以官方 Linux 产物就是 PyPI 上的 `cp312-abi3-manylinux_2_28_x86_64` wheel，`local-deriv/mistral-vibe.nix` 直接安装它（`format = "wheel"` + `autoPatchelfHook`）。

wheel 内含三部分，都是安装即用：

- Python 包 `vibe`，提供 `vibe`、`vibe-acp`、`vibe-app-server` 三个入口。
- `vibe/_bin/vibe-rs`：Rust TUI，预编译产物，交由 `autoPatchelfHook` 换成 NixOS 的 glibc。
- `mistralai_vibe_local_harness/_native.abi3.so`：wheel 内置的 Unified Harness 原生扩展（V8）。

3.2.5 的 app server 还会懒加载独立的 `mistralai.vibe.harness`，它不是上面的内置目录，不能因 wheel 已含 `mistralai_vibe_local_harness` 就删掉外部依赖。本地包因此同时固定安装 `mistralai-vibe-harness 0.1.49`、`mistralai-otel-observability 0.6.1` 和 `opentelemetry-exporter-otlp-common 0.66b1`；三个包也分别暴露为 flake 构建目标。`pythonImportsCheck` 覆盖 `vibe.app_server._agents_md_hooks` 与 `_unified_harness_backend_adapter`，避免只检查懒加载的 `import vibe` 而漏掉运行时依赖。

与 `pkgs.mistral-vibe` 的区别：nixpkgs 那条路线从源码重建 Rust TUI 与 V8 扩展，版本随频道走（锁定 nixpkgs 是 3.2.2）；本地包只做安装，版本立刻跟上游，代价是不覆盖其它架构，且要自己复核依赖放宽。

两个包都接在 `home/dev/ai.nix`：CLI 用本地 3.2.5 wheel，Vibe Desktop 作为桌面应用一起安装。nixpkgs 的 `pkgs.mistral-vibe`（3.2.2）留在频道里但不再被消费。Paseo 0.22.4 起要求 CLI >= 3.2.5（低版本切模型会改写全局配置，被标记为不可用），CLI 包需紧跟上游；Desktop 内置独立核心（1.9.0 内置 3.2.2），与 CLI 版本无关，但两者共享 `~/.vibe` 配置。

桌面端是另一条产物线：官方发 `vibe-<version>-x86_64-linux.AppImage`（Electron，内部主程序仍叫 `le-chat-desktop`，`.desktop` 里 `Name=Vibe`）。`local-deriv/vibe-desktop.nix` 用 `appimageTools.wrapType2`：构建期解包，运行期在 FHS 环境里跑 `AppRun`，因此不必 patch Electron 与 Chromium 的动态库，附带的 `rg`、`vibe-app-server` 与音频 helper 一并保留。

有一处需要额外补库：vendor 的 `native-keymap` 绑定链接 `libxkbfile.so.1`，默认 FHS 集合里没有，缺了会 dlopen 失败、退回不存在的 `Debug` 路径，表现为键盘布局拿到 null。所以 `extraPkgs` 里加了 `libxkbfile`。

```bash
nix-instantiate --parse local-deriv/vibe-desktop.nix
nix build .#vibe-desktop -L --no-link --print-out-paths
```

`Exec=vibe-desktop` 与 `Icon=vibe-desktop` 由包自己写进 `share/applications`，图标复用 AppImage 内 512×512 的 PNG。从终端直接跑会看到 portal 报 `An app id is required`（全局快捷键），那是没有 desktop 文件上下文时的正常告警，从菜单启动不会出现。

升级一个版本，三步：

```bash
# 1. 取新产物的 URL 与 sha256
curl -s https://pypi.org/pypi/mistral-vibe/json \
  | python3 -c 'import json,sys; [print(f["filename"], f["digests"]["sha256"]) for f in json.load(sys.stdin)["urls"] if "manylinux_2_28_x86_64" in f["filename"]]'
# 2. sha256 转成 Nix 的 SRI 形式
nix hash convert --hash-algo sha256 --to sri <sha256>
# 3. 改 version / url / hash 后再验证
```

升级时同步核对上游 `pyproject.toml` 的依赖变化。新增依赖先查 locked nixpkgs；确实缺包时按本仓库 `local-deriv/` 固定来源补包，不要为通过构建直接放进 `pythonRemoveDeps`。保留上述懒加载模块导入检查，再跑：

```bash
nix-instantiate --parse local-deriv/mistral-vibe.nix
nix build .#mistralai-vibe-harness .#mistralai-otel-observability .#opentelemetry-exporter-otlp-common .#mistral-vibe -L --no-link --print-out-paths
nix flake check . --no-build
nixos-rebuild dry-build --flake .
```

若出现 `No module named 'mistralai.vibe'`，先检查独立 harness 是否进入闭包，以及 app-server 懒加载模块是否通过导入检查；不要仅以 `vibe --version` 判断修复完成。

升级后还必须做一次 ACP initialize 握手（构建通过不代表 app-server/harness 链路运行时正常，Paseo 就是用这条协议连接的）：

```bash
python3 scripts/acp-smoke.py "$(nix build .#mistral-vibe --no-link --print-out-paths)/bin/vibe-acp"
# 期望输出：OK: protocolVersion=1 agent=@mistralai/mistral-vibe 3.2.5
```

### Token Monitor

上游 [Javis603/token-monitor](https://github.com/Javis603/token-monitor) 只在
GitHub Release 发 AppImage（Electron，MIT），AUR 的 `token-monitor-bin` 也只是
解包重打。`local-deriv/token-monitor.nix` 与 `vibe-desktop` 走同一条路线：
`appimageTools.wrapType2` 构建期解包、运行期 FHS 执行 `AppRun`，默认 FHS 集合
已够用（未加 `extraPkgs`）。包自己写入 desktop 入口（`Exec` 附带
`--ozone-platform=wayland`）。图标保留 AppImage 内 1024×1024 原图，并通过
`nativeBuildInputs` 中的 ImageMagick 生成 512×512、256×256 标准尺寸，供
Noctalia 等不扫描 1024×1024 目录的启动器使用。

2026-12-28 从 arch 容器迁移到宿主时，版本刻意保持 0.114.0（与容器内已验证版本
一致），避免迁移同时跨数据格式版本。上游发版频繁（2026-12 月平均每 1–2 天一个
版本），升级只改 `version` / `hash`：

```bash
# 1. 取新版本 AppImage 的 sha256（GitHub release 页面或 AUR PKGBUILD）
# 2. 转成 SRI
nix hash convert --hash-algo sha256 --to sri <sha256>
# 3. 改 version / hash 后验证
nix-instantiate --parse local-deriv/token-monitor.nix
nix build .#token-monitor -L --no-link --print-out-paths
nix flake check . --no-build
nixos-rebuild dry-build --flake .
```

构建通过不代表运行时正常：Electron 包必须做一次启动冒烟——启动后
`ss -ltnp '( sport = :17321 )'` 看到 Hub 监听，并用凭据里的 hostSecret 请求
`/api/stats` 返回 200 才算通过；非正常退出会在 `~/.config/Token Monitor/`
留下 `Singleton*` 锁，清理时一并删除。用法与排查见 [Token Monitor](token-monitor.md)。

## 已投稿包：Strata

Strata v1.0.0 的包定义和补丁统一在 `~/Projects/nix/nixpkgs-maintain/nixpkgs` 的 `feature/strata` 分支维护（`pkgs/by-name/st/strata/`），继续修改时创建该分支的任务 worktree。贡献规范、任务入口和验证记录在外层维护仓库中；本仓库不保存第二份 derivation。

`flake.nix` 的临时 `strata-nixpkgs` input 跟随 fork 的 `feature/strata` 分支，`flake.lock` 当前固定到提交 `e9b01117f28bcb546bea973820cf307fef1e1d6b`。本仓库只获取 `legacyPackages.x86_64-linux.strata`，保留独立包集的完整依赖版本。不要将系统 `nixpkgs` 改为 fork，也不要用系统包集重新 `callPackage` 该定义后宣称复用了原构建。

- 入口仍为 `nix build .#strata`；`home/productivity/files.nix` 只在主 DE 安装它，NextKDE 不安装。
- 普通偏好由应用维护可写的 `settings.toml`；Matugen 模板和 `theme-apply` 留在本地消费者，包没有本机路径或主题依赖。
- 包自带可信 helper、bubblewrap 与沙箱工具路径，不要求系统额外安装 `bubblewrap`。
- [PR #570118](https://github.com/NixOS/nixpkgs/pull/570118) 被合并且当前官方频道包含该包后，消费者改为 `pkgs.strata`，删除 `strata-nixpkgs` input 和锁项。

升级流程：在 nixpkgs 任务 worktree 中修改 → 先做快速检查与适用的 vet → 集中修复后执行一次最终构建、测试和 smoke → 记录并推送已验证提交 → `nix flake update strata-nixpkgs` 更新消费者锁项 → 系统 dry-build → 用户手动 switch。相同 derivation 的有效构建证据可复用，dry-build 不代表已应用。

```bash
nix eval --raw .#strata.drvPath
nix build .#strata --no-link --print-out-paths
nixos-rebuild dry-build --flake .#MechRevo-NixOS
```

## 更新已有包

升级前重新检查 changelog、许可证、构建系统、lockfile 和 release artifact。`nix-update` 可辅助修改，但完成后仍须人工审查 diff、重新构建、检查产物并运行 smoke test。

只有多次更新已经证明步骤稳定时才添加 `passthru.updateScript`，不为每个本地包预设更新框架。

## 故障排查

### 开发 shell 能编译，正常构建失败

`nix develop` 与 sandbox build 不完全等价。回到 `nix build .#<pname> -L`，按 unpack、patch、configure、build、check、install、fixup 的实际失败阶段处理。

### 程序构建成功但运行时找不到命令

如果程序通过 `PATH` 调用外部工具，仅放入 `buildInputs` 不够。使用 wrapper 或绝对 store path，并检查最终闭包。

### GUI 命令可运行但启动器不可见

检查 `$out/share/applications`、desktop entry 的 `Exec`、图标安装位置，以及 Home Manager 是否安装了正确输出。dry-build 不代表 launcher 已经刷新。若上游只有 1024×1024 图标，还需确认 `index.theme` 的 `Directories` 是否包含对应目录；Noctalia 不扫描未列出的目录，应安装 512/256 等标准尺寸。

### 出现意外的大闭包

```bash
nix path-info -S .#<pname>
nix why-depends .#<pname> <依赖 store path>
```

先定位依赖路径，再调整输入或 wrapper，不要凭体积猜测。

## 相关链接

- [约束与惯例](../constraints.md) — overlay、override、direct import 与验证边界
- [部署与维护](../deployment.md) — dry-build、switch 和回滚
- [文件管理器与归档工具](../productivity/files.md) — Strata 的用法、已知限制与回退
- [nix.dev：打包现有软件](https://nix.dev/tutorials/packaging-existing-software.html)
- [Nixpkgs Standard Environment](https://nixos.org/manual/nixpkgs/stable/#chap-stdenv)
- [Nixpkgs package tests](https://github.com/NixOS/nixpkgs/blob/master/pkgs/README.md#package-tests)
- memory：[noctalia-hicolor-icon-sizes](../../memory/cards/noctalia-hicolor-icon-sizes.md) — Noctalia 图标目录、标准尺寸与资产来源约束
- memory：[darkman-toggle-emoji-icon](../../memory/cards/darkman-toggle-emoji-icon.md) — 上游无图标时，经用户确认的本地 🌇 母版、许可证与同名桌面项覆盖决策
