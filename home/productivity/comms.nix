{ pkgs, ... }:

{
  home.packages = with pkgs; [
    qq
    localsend
    lan-mouse
  ];

  # 让 lan-mouse daemon 随图形会话独立常驻后台；
  # 之后按需打开/关闭 GUI 窗口仅附着或断开前端，不会中断键鼠共享。
  systemd.user.services.lan-mouse = {
    Unit = {
      Description = "Lan Mouse Software KVM Daemon";
      After = [ "graphical-session.target" ];
      Requisite = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.lan-mouse}/bin/lan-mouse daemon";
      Restart = "on-failure";
      RestartSec = 3;
      TimeoutStopSec = 5;
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  services.flatpak.packages = [
    "com.tencent.WeChat"
  ];

  services.flatpak.overrides = {
    "com.tencent.WeChat" = {
      Context = {
        filesystems = [
          "~/Downloads:rw"
          "~/Documents:rw"
          "/usr/share/fonts:ro"
          "xdg-data/fonts:ro"
          "/run/current-system/sw/share/fonts:ro"
        ];
        sockets = [ "x11" ];  # WeChat 4.1.1.7 Wayland 兼容问题，用 X11
      };
      Environment = {
        QT_IM_MODULE = "fcitx";
        GTK_IM_MODULE = "fcitx";
        XMODIFIERS = "@im=fcitx";
        ELECTRON_FORCE_SCALE_FACTOR = "1.5";
      };
    };
  };
}
