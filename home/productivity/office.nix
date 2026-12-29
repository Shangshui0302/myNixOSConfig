{ pkgs, ... }:

let
  # ONLYOFFICE 修复（2026-12-28）：
  #
  # 1. Qt 对话框中文方框：ONLYOFFICE 自带 Qt5 的 freetype 版本较旧，扫描宿主机
  #    新版思源字体（SourceHanSans 2.005）时报告 "offending font" 并中止整个
  #    fontconfig 初始化，导致文件选择器/提示框取不到任何中文字体。文档编辑区
  #    使用自带扫描器（AllFonts.js），不受影响。
  #    修复：为 FHS 容器生成独立的 fontconfig 配置，只扫描用户目录下旧版
  #    freetype 能正确解析的静态中文字体（宋体/雅黑/黑体/楷体/仿宋），排除
  #    /nix/store 中的思源等有问题字体，通过 extraBwrapArgs 注入 FONTCONFIG_FILE。
  #    Evidence: 容器内用宿主机 fontconfig 2.17.1 扫描时 2252 字体全部正常、
  #    零报错；仅 ONLYOFFICE 自带 Qt 栈报错。自定义配置下中文字体齐全、零报错。
  ooFontsConf = pkgs.writeText "onlyoffice-fonts.conf" ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
    <fontconfig>
      <dir prefix="xdg">fonts/MS</dir>
      <cachedir prefix="xdg">cache/fontconfig</cachedir>
    </fontconfig>
  '';

  # 2. 窗口周围模糊边距：ONLYOFFICE 10.0 无原生 Wayland 支持，XWayland 下窗口
  #    内容小于窗口表面，周围出现模糊边距（upstream DesktopEditors#2518）。
  #    修复：desktop 文件中添加官方参数 --system-title-bar，使用系统标题栏。
  onlyoffice-customized = pkgs.buildFHSEnv (
    pkgs.onlyoffice-desktopeditors.passthru.args
    // {
      extraBwrapArgs = (pkgs.onlyoffice-desktopeditors.passthru.args.extraBwrapArgs or [ ]) ++ [
        "--setenv"
        "FONTCONFIG_FILE"
        "${ooFontsConf}"
      ];
      extraInstallCommands =
        (pkgs.onlyoffice-desktopeditors.passthru.args.extraInstallCommands or "")
        + ''
          substituteInPlace $out/share/applications/onlyoffice-desktopeditors.desktop \
            --replace-fail "bin/onlyoffice-desktopeditors" "bin/onlyoffice-desktopeditors --system-title-bar"
        '';
    }
  );
in
{
  home.packages = with pkgs; [
    libreoffice-stable
    onlyoffice-customized
    wpsoffice-cn
    obsidian
    typora
    kdePackages.ghostwriter
    (pkgs.callPackage ../../local-deriv/zotero-bin.nix { })
    papers
    foliate
  ];
}
