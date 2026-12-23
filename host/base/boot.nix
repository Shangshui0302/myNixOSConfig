{ pkgs, ... }:

{
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  systemd.settings.Manager.DefaultTimeoutStopSec = 15;

  # per-uid unix in-flight fd 的上限由发送方 soft RLIMIT_NOFILE 决定（net/unix/scm.c:
  # too_many_unix_fds 比较 user->unix_inflight）。systemd 默认 1024:524288，
  # 会话跑几天后 Wayland/D-Bus 传 fd 会全面 ETOOMANYREFS，整个图形会话报废。
  # soft/hard 必须一起提；user manager 的 hard 天花板来自 user@.service，两级都要设。
  systemd.settings.Manager.DefaultLimitNOFILE = "1048576:1048576";
  systemd.user.settings.Manager.DefaultLimitNOFILE = "1048576:1048576";

  # /boot options intentionally override hardware-configuration.nix
  # (fmask/dmask 0077 vs auto-generated 0022) for stricter EFI permissions.
  # device is inherited from hardware-configuration.nix via merge.
  fileSystems."/boot" = {
    fsType = "vfat";
    options = [ "fmask=0077" "dmask=0077" ];
  };

  boot = {
    kernelPackages = pkgs.linuxPackages_zen;
    kernelModules = [ "ntfs3" ];
    binfmt.emulatedSystems = [ "aarch64-linux" ];
    kernelParams = [
      "amdgpu.dcdebugmask=0x40000"
      # AX200 (cc-a0-77.ucode) 在 5GHz 802.11ax 下反复触发固件内部断言：
      # 105 次 SW reset 的 UMAC PC 0x80472b00 / NMI_INTERRUPT_UNKNOWN 完全一致，
      # 全部发生在 HE 80MHz 链路上。关掉 11ax 退到 VHT 80MHz（~866 Mbit/s）验证。
      # 回退：删掉下面这行 → sudo nixos-rebuild switch → 重启。
      "iwlwifi.disable_11ax=Y"
    ];
  };

  system.stateVersion = "25.11";
}
