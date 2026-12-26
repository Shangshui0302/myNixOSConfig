---
title: Flake 配置管理
category: 架构
tags: [flake, nix, inputs, outputs, lock, reproducible]
updated: 2026-12-26
---

# Flake 配置管理

## 目录
1. [简介](#简介)
2. [inputs：外部依赖](#inputs外部依赖)
3. [outputs：系统装配](#outputs系统装配)
4. [统一检查入口](#统一检查入口)
5. [依赖锁定与跟随](#依赖锁定与跟随)
6. [装配流程](#装配流程)
7. [最佳实践](#最佳实践)
8. [相关链接](#相关链接)

## 简介

`flake.nix` 是整个仓库的统一入口，采用「系统级配置（`host`）+ 用户级配置（`home`）」的分层组织方式。它集中声明外部依赖，并在 `outputs` 的 `nixosConfigurations` 中定义具体主机配置；`flake.lock` 锁定所有依赖版本，确保跨时间、跨机器的可重现构建。

## inputs：外部依赖

`flake.nix` 的 `inputs` 部分声明了系统所需的全部外部来源：

- `nixpkgs`：跟随官方 `nixos-unstable`，作为系统、Home Manager 与默认包集来源；具体提交由 `flake.lock` 记录，`git checkout flake.lock` 即回退。
- `nixos-stable`：保留 `nixos-26.11` 稳定频道的锁定入口，当前没有消费者；每年 5 月 / 11 月发布后手动改成分支对应的 `nixos-YY.MM`。
- `scrolloverview-src` 固定在 `a8dcca6`，只获取源码（`flake = false`），由系统 Hyprland 构建；`hypr-dynamic-cursors` 直接使用 `nixpkgs` 原包 `pkgs.hyprlandPlugins.hypr-dynamic-cursors`。
- `nextkde`：固定上游提交 `3fa1d7006869bbd3404a05d362c6e6028e0fe3da`，跟随根 `nixpkgs`，提供 KOS 模块和包。
- `strata-nixpkgs`：临时固定 fork 提交，只消费其中的 Strata，包集与系统隔离；官方频道可用后移除。
- `wetypex`：WeTypeX 个人独立维护分支 flake（`Shangshui0302/fcitx5-wetypex`，原上游 `panxuc/fcitx5-wetypex` 已于 2026-12-14 停更），提交由 `flake.lock` 固定，依赖跟随根 `nixpkgs`；`host/base/input-method.nix` 直接使用其包参数设置个人功能和主题选项。
- `home-manager`：用户环境管理框架，跟随上游 `master`，与 `nixos-unstable` 同周期；上游的 release check 保持开启，用作版本护栏。
- `noctalia`：桌面壳模块；主桌面登录器由本地 `host/de/greeter.nix` 配置 greetd/tuigreet。
- `sops-nix`：机密管理与注入。
- `codex-desktop-linux`：Codex Desktop 的桌面发行来源。

所有依赖 nixpkgs 的输入通过 `inputs.nixpkgs.follows = "nixpkgs"` 复用主包集，模块统一使用 `pkgs`。外部桌面 shell 的例外见下文「依赖锁定与跟随」。

## outputs：系统装配

`outputs` 同时提供本地包、打包开发环境和名为 `MechRevo-NixOS` 的系统配置：

- `packages.x86_64-linux` 暴露全部 `local-deriv/` 手工包、WeTypeX 上游默认包别名、NextKDE 和临时 Strata 消费入口，可用 `nix build .#<pname>` 独立构建。NextKDE 分为 `nextkde-shell`（含天气，保留 `nextkde` 兼容别名）、`nextkde-apps`（日历/待办/计算器）、`nextkde-spatial-models`（固定空间壁纸模型）、`nextkde-platform-whitesur`（KOS 的 WhiteSur 明暗配色修正）和 `nextkde-qdbus6`（Qt 命令名兼容入口），只由对应 specialisation 消费。
- `devShells.x86_64-linux.packaging` 提供 `$nix-packaging` 流程使用的预取、更新、格式化和 ELF 诊断工具。
- `checks.x86_64-linux` 从 `checks/default.nix` 加载测试与仓库结构检查；`formatter.x86_64-linux` 使用锁定包集的 `nixfmt`。
- `nixosConfigurations.MechRevo-NixOS` 使用 `nixpkgs.lib.nixosSystem` 装配系统。

- `system` 指定为 `x86_64-linux`。
- `specialArgs` 将 `inputs` 与 `materialGnomeTheme` 传入系统模块。
- `modules` 列表组合本地 `host/default.nix`、sops-nix、Home Manager 与公共设置 `host/base/home-manager.nix`；NextKDE 入口也复用同一份公共设置。上游模块保持原来的导入层级，避免改变列表合并顺序。
- Home Manager 公共设置集中在 `host/base/home-manager.nix`：开启 `useGlobalPkgs`/`useUserPackages`，传递共享参数 `inputs` 与 `materialGnomeTheme`。不设置全局备份后缀；与未受管理的同名文件发生冲突时会阻止激活，显式设置 `force = true` 的文件会直接覆盖，且不生成备份。
- `host/default.nix` 选择 `home/home.nix`，`host/nextkde/default.nix` 选择 `home/nextkde.nix`，保持两个桌面用户入口独立。

```mermaid
flowchart TD
Start(["flake.nix 入口"]) --> Inputs["声明 inputs<br/>nixpkgs/home-manager/noctalia/sops-nix..."]
Inputs --> Outputs["outputs 定义"]
Outputs --> Packages["packages.x86_64-linux<br/>本地手工包"]
Outputs --> DevShell["devShells.x86_64-linux.packaging<br/>打包工具环境"]
Outputs --> NixOS["nixosSystem(system=x86_64-linux)"]
NixOS --> Host["host/default.nix + sops-nix"]
NixOS --> Shared["Home Manager 上游模块<br/>+ host/base/home-manager.nix 公共设置"]
Host --> MainHome["home/home.nix<br/>主桌面用户入口"]
Host -. specialisation .-> NextKDE["host/nextkde/default.nix"]
NextKDE --> NextHome["home/nextkde.nix"]
```

各子模块的组合方式：`host/default.nix` 导入共享的 `host/base/default.nix` 与主桌面的 session/greeter；`host/base/default.nix` 再集中导入硬件与系统服务。Home Manager 集成由系统装配入口显式导入。`home/base.nix` 导入两个变体共享的环境、开发、生产力和娱乐模块；主题与桌面模块由各自 HM 入口组合。

## 统一检查入口

```bash
nix flake check .
nixos-rebuild dry-build --flake .
# 格式化检查只针对本次修改的文件，按需追加路径：
nix fmt -- --check flake.nix
```

`nix flake check` 会求值 flake，并构建 `checks` 中的检查；`--no-build` 不运行测试，见 [Nix 命令说明](https://nix.dev/manual/nix/2.34/command-ref/new-cli/nix3-flake-check)。

| 检查 | 覆盖范围 |
| --- | --- |
| `mihomo-config-sync` | 已有的 Python 同步器测试，不访问真实订阅或运行中的服务 |
| `hyprland-policies` | `tests/` 目录中的 Lua 事件 mock，不启动或连接 Hyprland |
| `hyprland-scrolloverview` | 实际编译本地 ScrollOverview 插件，检查锁定源码与系统 Hyprland 的编译兼容性；不加载到桌面 |
| `theme-apply` | 用模拟会话测试主题分发，包含 Strata TOML 改写、拒绝写入与幂等性 |
| `theme-activation` | 从两个变体提取实际 HM 主题步骤，在临时 HOME 验证预演无写入、无会话调用，并测试非预演对照 |
| `repository-structure` | Wiki 文档登记、来源路径存在性、home/host Nix 模块覆盖，以及重复 YAML key |

单独运行一项：`nix build .#checks.x86_64-linux.repository-structure --no-link -L`。

`scripts/check-repo-structure.py` 只读 `wiki/_sources.yaml` 这一份映射。目录来源覆盖其下 Nix 模块。结构检查使用 `cleanSource` 和根 `.gitignore` 过滤自己的输入；这发生在 Nix 获取 flake **之后**，不能从最初的 store 源副本中移除文件。

需要额外核对本地记忆卡片时，复用检查所用的 Python 与 PyYAML 环境：

```bash
nix develop .#checks.x86_64-linux.repository-structure -c \
  python3 scripts/check-repo-structure.py --memory-root /home/lishangshui/myNixOSConfig/memory
```

未显式指定路径且当前仓库没有 `memory/cards/` 时，会明确提示跳过；显式指定后，目录或卡片缺失都报错。纯 flake 检查不依赖本机记忆。上述测试与 dry-build 均不应用配置，Lua mock 不证明桌面运行行为。

### 未跟踪文件的候选源码

在 Git 工作树根目录，`.` 选择 Git 输入：读取索引中路径的**工作树内容**，不是只读 HEAD。已跟踪文件即使匹配 `.gitignore` 也可能进入 store。显式 `path:.` 则按目录取源，不按 Git 过滤，可能连 `.git`、`memory/`、`.agent-teams/` 和未忽略的草稿一起复制；单独开 worktree 也不等于已筛选。

若测试需要新文件，不要暂存，也不要整体复制工作目录。先审阅已跟踪的改动，再从根目录点名**每个**允许进入 store 的未跟踪普通文件（替换下例路径，不用通配符）：

```bash
# Bash；在子 shell 中进行，失败时不会回到原目录继续执行 path:.
(
  set -eu
  candidate=$(python3 scripts/flake-candidate.py home/example.nix tests/test_example.py)
  cd -- "$candidate"
  find . -type f -print     # 核对清单；不要在候选目录中写日志或放私密文件
  nix flake check path:. --no-build --no-update-lock-file
  nixos-rebuild dry-build --flake path:.#MechRevo-NixOS --no-update-lock-file
)
```

脚本创建并输出一个私有临时目录，只复制当前已跟踪的普通文件（跳过删除项）和点名的新文件；拒绝被忽略的新文件、目录和符号链接，不操作 Git 索引。它不判断已选文件的内容是否敏感。生成时不要并行改动工作树；内容变化后重新生成。验证结束后可删除该临时目录；删除它不会撤回已进入 store 的副本。正式应用前，将需要的新文件按正常流程纳入 Git，再由用户从 Git flake 应用。

## 依赖锁定与跟随

- **依赖锁定**：`flake.lock` 记录所有直接与间接依赖的版本、提交哈希与来源，确保构建可重现。
- **依赖跟随**：`home-manager`、`sops-nix`、桌面 shell（`noctalia`、`caelestia`、`shell-switcher`）、AI 工具（`codex-desktop-linux` 等）全部通过 `follows` 复用根 `nixpkgs`，包统一取自 `pkgs`；`nixos-stable` 不参与装配，没有消费者。
- **投稿包例外**：`strata-nixpkgs` 保留已验证 revision 的包集，只取 `strata`；不替换系统包集、不配置 `follows` 或本地 overlay。
- **升级路径**：`nix flake update nixpkgs home-manager` 一起推进（两者必须同周期）；`nixos-stable` 只在真正开始消费时单独 `nix flake update nixos-stable`。配合 rebuild 验证，失败时用 `git checkout flake.lock` 回到上一个锁定状态。
- **临时 backport 例外**（2026-12-26）：当前 `cdaea047` 锁在 `host/base/compat.nix` 保留 GNUstep、Python doc 和 QQ 三个窄 overlay，分别对应上游 `#607236`、`#607232` 和 `#607145`。它们只用于让当前锁完成构建，不是永久包替换；移除条件与缓存代价见下方决策卡。
- **Hyprland 插件**：`hypr-dynamic-cursors` 随 `nixpkgs` 同步更新并命中官方缓存。ScrollOverview 的 revision 写在 input URL 中，单独更新锁不会越过 `a8dcca6`；要升级须先更改该 URL。更新 nixpkgs 或插件后需实际构建 ScrollOverview，具体步骤见 [Hyprland 插件更新](../desktop/hyprland.md#光标)。

```mermaid
graph LR
Root["flake.nix"] --> Lock["flake.lock<br/>依赖锁定"]
Root --> Host["host/default.nix"]
Root --> Home["home/home.nix<br/>NextKDE: home/nextkde.nix"]
Host --> SOPS["host/base/sops.nix"]
Home --> HM["home-manager 模块"]
Root --> Ext["外部依赖<br/>nixpkgs/home-manager/noctalia/sops-nix"]
```

## 装配流程

一次 `nixos-rebuild` 从 Flake 到用户环境的装配顺序：

```mermaid
sequenceDiagram
participant User as "用户"
participant Flake as "flake.nix"
participant HM as "Home Manager"
participant SOPS as "sops-nix"
participant Host as "host/default.nix"
participant Home as "home/home.nix"
User->>Flake : 调用 nixos-rebuild --flake
Flake->>Flake : 解析 inputs (nixpkgs, home-manager, noctalia, sops-nix...)
Flake->>Host : 加载系统模块集合
Host-->>SOPS : 启用并配置机密注入
Flake->>HM : 加载上游模块与公共集成设置
Host->>HM : 绑定当前桌面的用户入口
HM->>Home : 加载用户模块集合
Home-->>HM : 返回用户环境配置
Flake-->>User : 生成可重现的系统与用户配置
```

## 最佳实践

- 始终提交 `flake.lock` 锁定依赖，避免版本漂移。
- 通过 `follows` 复用 `nixpkgs`，减少版本碎片化。
- 手工包通过 `$nix-packaging` 维护，并用 flake package output 独立构建后再进入系统 dry-build。
- 打包辅助工具从 `nix develop .#packaging` 获取，不常驻安装到用户环境。
- 系统级变更用 `sudo nixos-rebuild switch --flake .`；用户级变更由 rebuild 自动处理。
- 缓存加速：在 `host/base/nix.nix` 配置多个 substituters（优先清华与中科大国内镜像，再回落到官方 `cache.nixos.org`、`nix-community.cachix.org`），并启用 `nix-command`、`flakes` 实验特性；`nh` 自动清理旧代际以维持磁盘空间。
  社区缓存连同公钥写在系统配置里，是因为 `substituters` 与 `trusted-public-keys` 属于受限设置，普通用户无法通过 flake 的 `nixConfig` 生效；放系统配置既不需要把个人账号提升成 `trusted-users`，也让缓存对所有人生效。

## 相关链接

- [系统架构总览](index.md)
- [主机系统架构与启动流程](host.md)
- [项目概述](../overview.md)
- 为何锁定 unstable 频道：[../../memory/cards/flake-unstable-strategy.md](../../memory/cards/flake-unstable-strategy.md)
- 当前临时构建 backport 的移除条件：[../../memory/cards/cdaea047-build-backports.md](../../memory/cards/cdaea047-build-backports.md)
