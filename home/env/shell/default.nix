{ pkgs, ... }:
{
  # Shell 域入口：包、别名、programs 配置、补全注册。
  # 桌面/应用专属补全在各自消费者模块（de/hyprland、de/niri、de/noctalia、leisure/player）。
  imports = [
    ./programs.nix
    ./completions.nix
  ];

  # Share user commands with login shells and desktop applications.
  xdg.localBinInPath = true;

  home.packages = with pkgs; [
    fzf bat fd blesh
  ];

  home.shellAliases = {
    # 2026-12-28: 移除 cat/grep/find/top/tree 的现代工具别名，恢复系统原始命令。
    # 原别名（cat=bat、grep=rg、find=fd、top=btop、tree=eza）导致传统命令参数
    # 不兼容（如 grep -iE 被 rg 解析为编码参数而报错）。现代工具仍可直接以
    # bat、rg、fd、btop、eza 调用（均有独立安装）。
    # host/base/desktop.nix sets SUDO_EDITOR = "nvim"; sudoedit avoids creating
    # root-owned state/cache files under $HOME.
    snvim = "sudoedit";
  };
}
