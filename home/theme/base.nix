{
  config,
  lib,
  pkgs,
  ...
}:

let
  # 仅在字体内容变更时同步并刷新缓存；源不可用时保留已有字体。
  copyMsCjkFonts = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${pkgs.coreutils}/bin/env PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.findutils
        pkgs.rsync
      ]
    }:$PATH \
      ${pkgs.bash}/bin/bash ${./sync-ms-fonts.sh} /persist/Fonts \
      "$HOME/.local/share/fonts/MS" ${pkgs.fontconfig}/bin/fc-cache
  '';

in
{
  # 共享主题基础（两 DE）：指针光标、字体、图标主题、深浅色。
  # gtk-theme：主 DE 运行时由 runtime.nix 的 theme-apply 设 Material-Gnome-Matugen；

  # Pointer cursor：「普通的鼠标指针」V1.5 修复版猫咪主题（B 站 up「HappyCadogt」）。
  # 上游仅按动态分发，官方 Linux XCursor 包随包入库于 local-deriv/cat-cursors/，
  # 保留全部六档原生尺寸（24/32/48/64/96/128）。纯 XCursor 格式：Hyprland 经 hyprcursor 未命中后
  # 回退 XCursor 加载（与原 Bibata 相同路径）。两 DE 共享本文件：NextKDE 下
  # GTK/XCursor 消费者同步生效，Plasma 自身光标仍以 kdeglobals 为源。
  home.pointerCursor = {
    enable = true;
    name = "cat-cursors";
    package = pkgs.callPackage ../../local-deriv/cat-cursors.nix { };
    size = 48;
    gtk.enable = true;
  };

  # MS CJK font aliases with native-first fallback chains.
  # When native MS fonts are installed (via home.activation → ~/.local/share/fonts/MS/),
  # fontconfig resolves to the real font. When not installed, falls back to open-source
  # alternatives that were configured during evaluation.
  xdg.configFile."fontconfig/conf.d/20-ms-office-cjk.conf".text = ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
    <fontconfig>
      <!-- Serif -->
      <alias><family>SimSun</family>
        <prefer><family>SimSun</family><family>Noto Serif CJK SC</family></prefer></alias>
      <alias><family>NSimSun</family>
        <prefer><family>NSimSun</family><family>Noto Serif CJK SC</family></prefer></alias>
      <alias><family>宋体</family>
        <prefer><family>SimSun</family><family>Noto Serif CJK SC</family></prefer></alias>

      <!-- Sans -->
      <alias><family>SimHei</family>
        <prefer><family>SimHei</family><family>Noto Sans CJK SC</family></prefer></alias>
      <alias><family>Microsoft YaHei</family>
        <prefer><family>Microsoft YaHei</family><family>Noto Sans CJK SC</family></prefer></alias>
      <alias><family>微软雅黑</family>
        <prefer><family>Microsoft YaHei</family><family>Noto Sans CJK SC</family></prefer></alias>
      <alias><family>黑体</family>
        <prefer><family>SimHei</family><family>Noto Sans CJK SC</family></prefer></alias>

      <!-- Kai -->
      <alias><family>KaiTi</family>
        <prefer><family>KaiTi</family><family>AR PL UKai CN</family></prefer></alias>
      <alias><family>楷体</family>
        <prefer><family>KaiTi</family><family>AR PL UKai CN</family></prefer></alias>

      <!-- FangSong -->
      <alias><family>FangSong</family>
        <prefer><family>FangSong</family><family>AR PL UMing CN</family></prefer></alias>
      <alias><family>仿宋</family>
        <prefer><family>FangSong</family><family>AR PL UMing CN</family></prefer></alias>

      <!-- Serif (Latin) -->
      <alias><family>Times New Roman</family>
        <prefer><family>Times New Roman</family><family>Noto Serif CJK SC</family></prefer></alias>

      <!-- DengXian -->
      <alias><family>DengXian</family>
        <prefer><family>DengXian</family><family>Noto Sans CJK SC</family></prefer></alias>
      <alias><family>等线</family>
        <prefer><family>DengXian</family><family>Noto Sans CJK SC</family></prefer></alias>
    </fontconfig>
  '';

  # Default font families — Inter（UI 拉丁）、Source Serif 4（阅读拉丁）、Iosevka（终端/代码）。
  # 中文回退两栈都用 Source Han + Noto CJK；等宽中文由 Sarasa Mono SC 提供。
  xdg.configFile."fontconfig/conf.d/30-default-fonts.conf".text = ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
    <fontconfig>
      <!-- Sans-serif (UI, apps) -->
      <match target="pattern">
        <test name="family"><string>sans-serif</string></test>
        <edit name="family" mode="prepend" binding="strong">
          <string>Inter</string>
          <string>Source Han Sans</string>
          <string>Noto Sans CJK SC</string>
        </edit>
      </match>

      <!-- Serif (body text, reading) -->
      <match target="pattern">
        <test name="family"><string>serif</string></test>
        <edit name="family" mode="prepend" binding="strong">
          <string>Source Serif 4</string>
          <string>Source Han Serif</string>
          <string>Noto Serif CJK SC</string>
        </edit>
      </match>

      <!-- Monospace (terminal, code editor) -->
      <match target="pattern">
        <test name="family"><string>monospace</string></test>
        <edit name="family" mode="prepend" binding="strong">
          <string>Iosevka Nerd Font</string>
          <string>JetBrainsMono Nerd Font</string>
          <string>Sarasa Mono SC</string>
          <string>Noto Sans CJK SC</string>
        </edit>
      </match>
    </fontconfig>
  '';

  # MS CJK 字体激活（字体域内聚；见文件头注释）
  home.activation.copyMsCjkFonts = copyMsCjkFonts;

  # 共享图标主题；主 DE 的 GTK 颜色由 gtk-matugen.nix 管理。
  home.packages = with pkgs; [
    papirus-icon-theme
  ];

  # GTK4/libadwaita apps need gsettings schemas to read color-scheme
  home.sessionVariables.XDG_DATA_DIRS = "${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}:\${XDG_DATA_DIRS}";

  # 共享 dconf：图标主题（深浅色由各桌面变体自行决定）。
  dconf.settings = {
    "org/gnome/desktop/interface" = {
      icon-theme = "Papirus";
    };
  };
}
