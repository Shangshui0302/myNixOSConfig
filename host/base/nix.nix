{ ... }:

{
  nix.settings.substituters = [
    "https://cache.nixos.org/"
    "https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store/"
    "https://mirrors.ustc.edu.cn/nix-channels/store/"
    "https://nix-community.cachix.org"
  ];

  # 由 root 写进 /etc/nix/nix.conf 才算可信：普通用户不能设置 substituters
  # 和 trusted-public-keys（受限设置），所以社区缓存放在这里，而不是 flake 的
  # nixConfig 里——那样只有 trusted-users 才能生效。cache.nixos.org 的公钥必须
  # 一并列出，否则默认值被覆盖，官方缓存反而失效。
  nix.settings.trusted-public-keys = [
    "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
    "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
  ];

  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  nixpkgs.config.allowUnfree = true;

  # Zotero 10 仍依赖 ESR 140；仅放行锁定的运行时版本，升级引擎后移除此例外。
  nixpkgs.config.permittedInsecurePackages = [
    "firefox-esr-140-bin-unwrapped-140.17.0esr"
  ];

  programs.nh = {
    enable = true;
    flake = "/home/lishangshui/myNixOSConfig";
    clean = {
      enable = true;
      dates = "weekly";
      extraArgs = "--keep 10 --keep-since 7d";
    };
  };
}
