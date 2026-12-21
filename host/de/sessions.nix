{
  config,
  pkgs,
  inputs,
  ...
}:

{
  # System-level session integration shared by the Hyprland/niri DE.
  programs.hyprland = {
    enable = true;
    xwayland.enable = true;
    withUWSM = true;
  };

  # HiDPI display scale for main DE sessions
  environment.sessionVariables = {
    GDK_SCALE = "2";
  };

  # Main DE Fcitx5 theme addons & classicui fallback configuration
  i18n.inputMethod.fcitx5 = {
    settings.addons.classicui.globalSection = {
      Theme = "mellow-matugen";
      DarkTheme = "mellow-matugen-dark";
      UseDarkTheme = "True";
      "Vertical Candidate List" = "True";
    };
  };

  # Expose niri's session entry to greetd; its actual user configuration stays in Home Manager.
  services.displayManager.sessionPackages = [ pkgs.niri ];

  # Umbriel：Noctalia 自家 wlroots 合成器，作为并行会话试用（不替换 niri / Hyprland）。
  # 模块自己注册 sessionPackage、systemd user 单元与 xdg-desktop-portal-umbriel；
  # 用户配置在 home/de/umbriel.nix。
  programs.umbriel.enable = true;

  # GUI privilege requests use polkit-1, independently of sudo or the lockscreen.
  # Face recognition may succeed on its own; failure continues to pam_unix.
  security.pam.services.polkit-1.howdy = {
    enable = true;
    control = "sufficient";
  };

  # Polkit 127 isolates physical devices from PAM helpers. Expose Howdy's IR
  # camera while retaining the upstream strict device policy and other hardening.
  systemd.services."polkit-agent-helper@".serviceConfig = {
    PrivateDevices = false;
    DeviceAllow = [ "${config.services.howdy.settings.video.device_path} rw" ];
  };

  # Strata resolves integration interpreters only from system directories (/run/current-system/sw/bin).
  environment.systemPackages = [
    (pkgs.python3.withPackages (ps: [ ps.pygobject3 ]))
  ];

  xdg.portal = {
    # Select Strata only for file dialogs; keep the original compositor/GTK
    # defaults for other interfaces and the shared KWallet credential provider.
    extraPortals = [
      inputs.strata-nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system}.strata.fileChooserPortal
      pkgs.xdg-desktop-portal-gtk
      pkgs.kdePackages.kwallet
      pkgs.xdg-desktop-portal-wlr
      pkgs.darkman
    ];

    config.hyprland = {
      default = [
        "hyprland"
        "gtk"
      ];
      "org.freedesktop.impl.portal.FileChooser" = [ "strata" "gtk" ];
      "org.freedesktop.impl.portal.Settings" = [ "darkman" ];
      "org.freedesktop.impl.portal.Secret" = [ "kwallet" ];
      "org.freedesktop.impl.portal.ScreenCast" = [ "hyprland" ];
      "org.freedesktop.impl.portal.Screenshot" = [ "hyprland" ];
    };

    config.niri = {
      default = [
        "wlr"
        "gtk"
      ];
      "org.freedesktop.impl.portal.ScreenCast" = [ "wlr" ];
      "org.freedesktop.impl.portal.Screenshot" = [ "wlr" ];
      "org.freedesktop.impl.portal.FileChooser" = [ "strata" "gtk" ];
      "org.freedesktop.impl.portal.Settings" = [ "darkman" ];
      "org.freedesktop.impl.portal.Secret" = [ "kwallet" ];
    };
  };
}
