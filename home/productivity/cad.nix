{ pkgs, ... }:

{
  home.packages = with pkgs; [
    # 机械 CAD / 参数化建模
    freecad # 1.x 默认 Qt6 + Wayland 原生构建
    openscad-unstable # 带 Manifold 内核的纯代码 CSG 建模
    openscad-lsp

    # 通用 3D 建模与渲染
    blender

    # 电气 / PCB 设计与立创库导入
    kicad # 完整版（含官方 3D 封装库，便于导 STEP 与 FreeCAD 配合）
    easyeda2kicad
    (pkgs.callPackage ../../local-deriv/lceda-pro.nix { })

    # 轻量 CLI 3D 查看与离屏渲染（便于 AI 多视角自检 STEP/STL/GLB）
    f3d
  ];
}
