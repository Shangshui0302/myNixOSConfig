---
title: CAD、3D 与电气设计工具
category: 生产力
tags: [freecad, openscad, blender, kicad, easyeda2kicad, lceda-pro, f3d, uv, cad, eda, 3d]
updated: 2026-12-25
---

# CAD、3D 与电气设计工具

本机在 Home Manager 的 `home/productivity/cad.nix` 中提供机械设计、通用 3D 建模与电气/PCB 设计套件（含本地打包的嘉立创 EDA 专业版），并在 `home/dev/tools.nix` 中提供 `uv` 供项目级 Python Code-CAD（如 `build123d`）按需使用。

## 工具清单与分工

| 工具 | 包名 | 定位 | AI / CLI 协作方式 |
|------|------|------|-------------------|
| FreeCAD | `freecad` | 机械参数化 CAD（草图、特征树、装配、工程图） | `freecadcmd` 无头运行 Python 脚本生成 `.FCStd` / STEP，GUI 手动微调 |
| OpenSCAD | `openscad-unstable` + `openscad-lsp` | 代码式 CSG 3D 建模（Manifold 内核） | 纯文本 `.scad` + CLI 导出 STL/3MF，适合 3D 打印件与快速结构原型 |
| Blender | `blender` | 通用 3D 建模、材质与渲染 | `blender -b --python script.py` 无头建模与出图 |
| KiCad | `kicad` | 原理图与 PCB 设计（含完整官方 3D 封装库） | 纯文本 `.kicad_sch` / `.kicad_pcb` + `kicad-cli`（ERC/DRC、Gerber、BOM、STEP） |
| easyeda2kicad | `easyeda2kicad` | 立创商城器件库导入 | CLI 拉取立创符号、封装与 3D 模型到 KiCad |
| JLCEDA Pro（嘉立创 EDA 专业版） | `lceda-pro`（本地包 `local-deriv/lceda-pro.nix`） | 原理图、PCB、`.eprj3` 工程与立创生态设计 | `lceda-pro` CLI 及 `lceda-pro --mcp stdio` MCP 服务（宿主机原生运行，无容器 D-Bus/管道问题） |
| F3D | `f3d` | 轻量 3D 查看与离屏截图器 | CLI 渲染 STEP/STL/GLB 多视角 PNG 供 AI 自检 |
| uv | `uv`（位于 `home/dev/tools.nix`） | Python 环境管理 | 配合主机 `nix-ld` 在项目目录独立运行 `build123d` |

## 常用工作流

### 机械件与行业协作（STEP 互通）

- **对外协作与发厂（SolidWorks / CNC / 注塑）**：统一使用 **STEP（`.step` / `.stp`）** 作为交换格式。优先在 FreeCAD 或项目级 `build123d`（输出 STEP）中建模，再通过 FreeCAD 装配、出工程图或手动微调。
- **3D 打印与参数化外壳**：可直接用 OpenSCAD 编写 `.scad` 并导出 STL/3MF；若后续需要和 SolidWorks 协作，不要直接发 `.scad` 或 STL，改用 FreeCAD / `build123d` 出 STEP。
- **AI 视觉自检**：用 `f3d` 对导出的 STEP/STL 生成离屏多视角截图，确认几何与开孔位置后再人工打开复核。

```bash
# 无头渲染 STEP 预览图
f3d --output=preview.png part.step

# OpenSCAD CLI 导出 3MF（启用 Manifold 后端）
openscad --backend=Manifold -o part.3mf part.scad

# KiCad CLI 导出 PCB 的 3D STEP 模型供 FreeCAD 做外壳
kicad-cli pcb export step -o board.step project.kicad_pcb
```

### 按需使用 build123d（不污染全局 Python）

```bash
mkdir my-part && cd my-part
uv init
uv add build123d
uv run python main.py
```

## 配置归属

| 配置 | 位置 |
|------|------|
| FreeCAD、OpenSCAD、Blender、KiCad、easyeda2kicad、JLCEDA Pro、F3D | `home/productivity/cad.nix` |
| JLCEDA Pro 本地包定义 | `local-deriv/lceda-pro.nix`（独立构建 `nix build .#lceda-pro`） |
| 生产力模块导入入口 | `home/productivity/default.nix` |
| `uv`（Python 工具链） | `home/dev/tools.nix` |

修改后先执行语法和 `dry-build` 检查，再由用户手动应用：

```bash
nix-instantiate --parse home/productivity/cad.nix
sudo nixos-rebuild switch --flake .
```

## 故障排查

- **FreeCAD 在 Hyprland/niri 下显示异常**：锁定 `nixpkgs` 中的 `freecad` 1.1.x 默认为 Qt6 + Wayland 构建；如遇个别插件或 OpenGL 视图兼容问题，可临时以 `QT_QPA_PLATFORM=xcb freecad` 验证是否由 Wayland 引起。
- **uv 安装的原生 Python 轮子（如 OCP/build123d）报缺少动态库**：确认主机已启用 `programs.nix-ld`（见 `host/base/compat.nix`）。

## 相关链接

- [图像与视频工具](graphics.md)
- [办公软件套件](office.md)
- [Nix 手工打包](../dev/nix-packaging.md)
- [约束与惯例](../constraints.md)
