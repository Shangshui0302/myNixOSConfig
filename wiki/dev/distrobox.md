---
title: Distrobox
category: dev
tags: [distrobox, podman, containers]
updated: 2026-12-25
---

# Distrobox

Distrobox 用 Podman 创建和管理 Linux 发行版容器，每个容器与主机共享 HOME 目录、X11/Wayland、音频、USB 等资源，实现"在其他发行版里跑应用"而无需完整虚拟机。

## 架构

```
Nix / Home Manager → Containerfile → Podman 镜像
                   → assemble manifest → Distrobox 容器 (arch / ubuntu)
                                          └→ ~/distrobox/<name> 持久化 home
```

- **引擎**：Podman（rootless，DNS 已开启）
- **网络**：Mihomo TUN 全局代理 + Docker Hub 镜像加速（`docker.1ms.run`）
- **配置管理**：manifest、Containerfile 和 `distrobox-images` 命令由 Nix 管理
- **镜像状态**：Podman 保存构建结果，Home Manager activation 不自动联网构建
- **用户状态**：项目和容器 home 保存在 `~/distrobox/<name>`，独立于容器生命周期
- **用户配置**：Bash、ble.sh、Fish、Starship、Neovim 和宿主机 Fontconfig/字体入口由 Home Manager 同步到各 container home

## 预配置容器

`distrobox-assemble create` 一键创建以下容器：

| 容器名 | 镜像 | 用途 |
|--------|------|------|
| `arch` | localhost/distrobox-arch:managed | Arch Linux 滚动兼容容器（AUR / AppImage，内置 `paru-bin`） |
| `ubuntu` | localhost/distrobox-ubuntu:managed | Ubuntu LTS 兼容容器（`.deb` / 闭源厂商二进制兜底） |

### 创建预配置容器

先应用 Home Manager 配置，再按需构建镜像：

```bash
distrobox-images build arch
distrobox-images build ubuntu   # 按需构建
```

构建不会替换现有容器。先查看 assemble 计划：

```bash
distrobox-images plan arch
```

确认需要迁移时，再显式执行 `distrobox assemble create --replace --name arch`。
替换前应停止目标容器并确认 `~/distrobox/arch` 中的持久数据可用。

## 常用操作

### 容器管理

```bash
# 列出所有容器
distrobox list

# 创建新容器
distrobox create -n <name> -i <image> --yes

# 删除容器
distrobox rm <name> --force

# 停止 / 启动
distrobox stop <name>
podman start <container_id>
```

### 进入容器

```bash
# 交互式进入
distrobox enter <name>

# 在容器中执行单个命令
distrobox enter <name> -- <command>
```

### 导出应用到主机

```bash
# 导出容器中的 app 到主机应用菜单
distrobox enter <name> -- distrobox-export --app <app_name>

# 导出二进制
distrobox enter <name> -- distrobox-export --bin /usr/bin/<binary>
```

### 启动器入口

启动器中的 Arch、Ubuntu 由 Home Manager 管理，点击后打开终端并进入对应容器。
两个 `.desktop` 文件随配置更新，避免上游生成入口中写死的旧 Nix store 路径被回收后失效。
应用时直接替换现有的同名入口，不生成备份；如需保留自定义入口内容，应在应用前另行保存。现有发行版图标保持不变。
入口的附加操作 `Remove` 会删除对应容器。

修改后执行 `sudo nixos-rebuild switch --flake .` 应用；构建或 dry-build 不会更新活动入口。
这些入口由 `home/dev/containers.nix` 统一维护，不再对容器运行 `distrobox generate-entry` 覆盖它们。
容器内应用仍通过 `distrobox-export` 自行导出。

## 配置说明

| 文件 | 用途 |
|------|------|
| `host/base/containers.nix` | Podman 服务、distrobox 包、镜像加速 |
| `home/dev/containers.nix` | 镜像管理命令、assemble manifest（含 `/run/dbus`、`/run/avahi-daemon` 挂载）、字体共享与容器启动器入口 |
| `home/dev/container-images/*.Containerfile` | `arch` / `ubuntu` 两个发行版的基础镜像与兼容底座清单 |
| `home/dev/container-images/manage.sh` | 构建、预览和状态检查实现 |
| `~/.config/distrobox/distrobox.ini` | Nix 生成的容器清单 |
| `~/.config/distrobox/images/` | Nix 部署的只读镜像配方 |

Containerfile 是镜像的声明式来源；Podman image、容器可写层和包管理数据库都是可变运行状态。
更新软件版本时修改配方并重新构建，不能把容器内手工升级当作可重建来源。
两份配方分别基于 `quay.io/toolbx/arch-toolbox:latest` 与 `quay.io/toolbx/ubuntu-toolbox:24.04`（不锁死单次 digest，避免 Quay.io 回收历史层后导致按需重建报 `manifest unknown`）；发行版仓库中的软件包版本仍随仓库更新，
所以当前目标是可审查、可重建的功能环境，而不是逐字节相同的镜像。

### Shell 与 Neovim 配置

Home Manager 在每个 `~/distrobox/<name>` 中维护以下入口：

- `.bashrc`、`.config/fish`、`.config/starship.toml` 指向主机当前 Home Manager 配置；
- `.config/blesh/init.sh` 指向主机 ble.sh 配置；
- `.config/nvim/init.lua` 使用 `home/dev/nvim/init.lua`，同时链接宿主的 `.config/nvim/colors`、`.config/nvim/art`、`.local/share/nvim/site/pack/hm` 和 `.cache/matugen/nvim-colors.lua`；
- `.local/bin/nvim` 指向 `programs.neovim.finalPackage`，复用主机的 Nix 插件闭包与 `extraPackages`；
- `.local/bin/starship` 指向 Nix 提供的 Starship；
- `.local/bin/xdg-open` 通过 `host-spawn` 调用宿主默认应用，并固定使用宿主 Home
  作为工作目录，避免容器中的 `/run/host/...` 路径导致启动失败；
- `.ssh` 指向宿主 `~/.ssh`，让容器里的 `ssh`、`git` 和 DSH 的 dsh-ssh 插件复用宿主的
  SSH 配置、`known_hosts` 与私钥。私钥带 passphrase，实际由宿主会话的 gcr ssh-agent
  解锁；dsh-ssh 的主机条目因此使用 agent 认证而不是直读私钥。
- `.local/share/fonts` 指向宿主 `~/.local/share/fonts`，`.config/fontconfig/fonts.conf`
  引入 `/run/host/etc/fonts/conf.d/00-nixos-cache.conf` 与宿主 `~/.config/fontconfig/conf.d`，
  容器内 GUI 应用可直接复用宿主机所有中文字体、MS 字体与 Nerd Fonts（随宿主 `switch` 自动同步，无需重建容器）。

因此容器重建不会依赖旧容器可写层中的配置。Neovim 必须通过容器 home 的
`.local/bin/nvim` 启动；Fish 的 Distrobox PATH 规则会确保它优先于 `/usr/bin/nvim`。

Fish 配置目录和 universal variables 继续与宿主共用。启动配置使用
`DISTROBOX_ENTERED` 判断容器环境，再将容器的 `$HOME/.local/bin` 和发行版
命令目录放到当前进程 PATH 前面，不写共用的 `fish_user_paths`。宿主用户命令目录
由 Home Manager 的会话 PATH 管理。修改需应用 Nix 配置后生效。

### 容器内 D-Bus、DNS 与 `.local` 解析

`distrobox.ini` 统一向 `arch` 和 `ubuntu` 挂载了宿主的 `/run/dbus` 与 `/run/avahi-daemon`：

- `/run/dbus`：让容器内 Electron/GTK/Qt 应用直连宿主 system D-Bus，不再报 `system_bus_socket` 缺失。
- `/run/avahi-daemon` + `nss-mdns`（`arch.Containerfile` 和 `ubuntu.Containerfile` 均已将 `mdns4_minimal` 写入 `/etc/nsswitch.conf` 的 `hosts:` 链）：让容器内 `ssh`/`git` 可解析局域网 `.local` 主机名。

以上挂载和镜像配置属于容器创建期能力：改配方后需 `distrobox-images build <name>` 并 `distrobox assemble create --replace --name <name>` 一次生效；之后 `arch` 直接在容器内 `paru -Syu` 滚动即可，无需反复重构镜像。解析不存在的 `.local` 会等约 5 秒 mDNS 超时（宿主 NixOS 同样如此），属预期行为。

### 镜像加速

Docker Hub 走 `docker.1ms.run` 镜像代理，Quay 直连：

```bash
# 查看生效的 registries 配置
cat /etc/containers/registries.conf
```

## 故障排查

```bash
# 检查 podman 状态
systemctl --user status podman

# 检查容器列表
distrobox list

# 查看容器日志
podman logs <container_name>

# 进入容器失败时，尝试直接用 podman 启动
podman start <container_name>
podman exec -it <container_name> /bin/bash

# 测试 podman 网络
podman run --rm alpine:latest wget -qO- https://archlinux.org
```

### 常见问题

| 问题 | 可能原因 | 解决 |
|------|----------|------|
| 拉镜像失败 | 代理未运行 | `systemctl status mihomo` |
| `distrobox list` 为空 | 未创建容器 | 先构建镜像，再运行 `distrobox assemble create` |
| manifest 引用的镜像不存在 | 尚未构建 Nix 管理的镜像 | `distrobox-images build <name>` |
| 进入容器报错 | 容器未启动 | `podman start <container_name>` |
| 启动器中的容器图标点击无反应 | 旧入口引用了已不存在的 Nix store 路径 | 应用 Home Manager 配置，更新 Arch、Ubuntu 入口 |
| 容器内网页链接无法打开 | `host-spawn` 继承了宿主不存在的 `/run/host/...` 当前目录 | 确认使用 Home Manager 管理的 `~/.local/bin/xdg-open` |
| 容器内无网络 | podman 网络异常 | `podman system reset --force` 后重建 |
| assemble 未找到命令 | distrobox 未安装 | rebuild 确认 `host/base/containers.nix` 已生效 |

## 相关链接

- [Mihomo 代理](../networking/mihomo.md) — 容器流量走 TUN 全局代理，Docker Hub 走镜像加速
- [wiki 首页](../README.md)
