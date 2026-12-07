{ config, pkgs, ... }:

{
  security.rtkit.enable = true;
  security.polkit.enable = true;

  services.flatpak.enable = true;

  services.pipewire = {
    enable = true;
    pulse.enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
  };

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };
  services.printing.enable = true;

  # 三档（power-saver / balanced / performance）电源管理已改由 TLP 接管：
  # 档位映射与开关在 host/base/tlp.nix（powerTlp.*），ppd 的启用/关闭也归它管
  # （TLP 提供 ppd 兼容的 D-Bus 接口，两者不能同时开）。
  services.upower.enable = true;

  services.fstrim.enable = true;

  services.howdy = {
    enable = true;
    # Howdy uses 2D image processing, not OpenCV's VTK-based 3D visualization.
    # Keep opencv4Full's GTK/V4L2 support, but avoid the broken VTK 9.5 PEGTL lookup.
    package = pkgs.howdy.override {
      python3 = pkgs.python3.override {
        packageOverrides = final: prev: {
          opencv4Full = prev.opencv4Full.override { enableVtk = false; };
        };
      };
    };
    settings = {
      # PAM_TEXT_INFO lets polkit show face authentication before requesting a password.
      core.detection_notice = true;
      video = {
        # RGB and IR share a by-id name; by-path selects the internal IR interface.
        device_path = "/dev/v4l/by-path/pci-0000:64:00.4-usb-0:1:1.2-video-index0";
        dark_threshold = 100;
        device_format = "v4l2";
      };
    };
  };

  security.pam.services = {
    sudo.howdy = { enable = true; control = "sufficient"; };
    su.howdy = { enable = true; control = "sufficient"; };
    login.howdy = { enable = true; control = "sufficient"; };
  };

  # 会话前置进程（greetd → uwsm → systemctl --user）不经 systemd unit，
  # 用 pam_limits 与 DefaultLimitNOFILE 对齐，避免它们拿默认的 nofile 1024。
  security.pam.loginLimits = [
    { domain = "*"; type = "-"; item = "nofile"; value = "1048576"; }
  ];

  services.gvfs.enable = true;

  environment.systemPackages = [
    pkgs.ntfs3g
    # Scope JACK's library path to clients launched with pw-jack.
    config.services.pipewire.package.jack
  ];

  boot.kernel.sysctl."fs.inotify.max_user_watches" = 524288;
}
