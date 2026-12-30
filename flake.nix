{
  description = "MechRevo-NixOS configuration";
  inputs = {
    # 系统基础、HM 与默认包集跟随官方 unstable；具体提交由 flake.lock 记录。
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    # 稳定频道备用源：目前没有消费者，只保留锁定入口。
    # 每年 5 月 / 11 月发布后手动改成分支对应的 nixos-YY.MM。
    nixos-stable.url = "github:nixos/nixpkgs/nixos-26.11";
    # Track upstream source without importing its separate Hyprland/toolchains.
    scrolloverview-src = {
      # Keep the last revision before decoration hooks: Hyprland 0.57
      # misrelocates renderRect's short branch and crashes in the new hook.
      url = "github:yayuuu/hyprland-scroll-overview/a8dcca6fe3ddc2164774cb6925bc67c0b974a78f";
      flake = false;
    };
    nextkde = {
      # Includes the post-v0.1.1 Nix module/deployment fixes; upgrades are explicit.
      url = "github:NextKde/NextKde/3fa1d7006869bbd3404a05d362c6e6028e0fe3da";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Temporary consumer of the tested package in nixpkgs PR #570118.
    # Use pkgs.strata and remove this input once our official channel includes it.
    strata-nixpkgs.url = "github:Shangshui0302/nixpkgs?ref=feature/strata";
    home-manager = {
      # master 与 unstable 同周期，release check 保持开启作为版本护栏。
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # 桌面 shell 与 AI 工具跟随 latest，compositor 留在 stable。
    noctalia = {
      url = "github:noctalia-dev/noctalia-shell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    caelestia = {
      url = "github:caelestia-dots/shell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # ChatGPT/Codex 桌面端：社区 flake 打包 OpenAI 官方 Linux .deb，版本比
    # nixpkgs 的 chatgpt 包更新。确认保留这个源，不切换到 nixpkgs 官方打包。
    codex-desktop-linux = {
      url = "github:ilysenko/codex-desktop-linux";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    shell-switcher = {
      url = "github:Shangshui0302/shell-switcher";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    fcitx5-matugen-theme = {
      url = "github:Shangshui0302/fcitx5-mellow-themes-matugen";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    wetypex = {
      url = "github:Shangshui0302/fcitx5-wetypex";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
  };
  outputs =
    { nixpkgs, ... }@inputs:
    let
      system = "x86_64-linux";
      mkPkgs =
        src:
        import src {
          inherit system;
          config.allowUnfree = true;
        };
      pkgs = mkPkgs nixpkgs;
      # GTK3/4 主题基础供 Matugen 使用；不安装 GNOME Shell 主题。
      materialGnomeTheme = import ./local-deriv/material-gnome-theme.nix {
        inherit pkgs;
        wallpaper = ./assets/nixos_logo.png;
      };
    in
    {
      packages.${system} = {
        nextkde-shell = pkgs.callPackage ./local-deriv/nextkde-shell.nix {
          src = inputs.nextkde;
          buildWeather = true;
        };
        nextkde = inputs.self.packages.${system}.nextkde-shell;
        nextkde-apps = pkgs.callPackage ./local-deriv/nextkde-apps.nix {
          src = inputs.nextkde;
        };
        nextkde-sync-shell = pkgs.callPackage ./local-deriv/nextkde-sync-shell.nix {
          kos = inputs.self.packages.${system}.nextkde-shell;
        };
        nextkde-platform-whitesur = pkgs.callPackage ./local-deriv/nextkde-platform-whitesur.nix {
          src = inputs.nextkde;
        };
        nextkde-spatial-models = pkgs.callPackage ./local-deriv/nextkde-spatial-models.nix { };
        nextkde-qdbus6 = pkgs.callPackage ./local-deriv/nextkde-qdbus6.nix { };
        nextkde-session-tools = pkgs.callPackage ./local-deriv/nextkde-session-tools.nix { };
        kmusic = pkgs.callPackage ./local-deriv/kmusic.nix { };
        mygo-music = pkgs.callPackage ./local-deriv/mygo-music.nix { };
        go-musicfox-icon = pkgs.callPackage ./local-deriv/go-musicfox-icon.nix { };
        darkman-icon = pkgs.callPackage ./local-deriv/darkman-icon.nix { };
        # Upstream defaults; host/base/input-method.nix selects this host's options.
        fcitx5-wetypex = inputs.wetypex.packages.${system}.fcitx5-wetypex;
        wps-guarded = pkgs.callPackage ./local-deriv/wps-guarded.nix { };
        zotero-bin = pkgs.callPackage ./local-deriv/zotero-bin.nix { };
        digup = pkgs.callPackage ./local-deriv/digup.nix { };
        dsh-x = pkgs.callPackage ./local-deriv/dsh-x.nix { };
        dsh-x-node = inputs.self.packages.${system}.dsh-x.runtimeNode;
        mnemon = pkgs.callPackage ./local-deriv/mnemon.nix { };
        agent-reach = pkgs.callPackage ./local-deriv/agent-reach.nix { };
        opencli = pkgs.callPackage ./local-deriv/opencli.nix { };
        # 官方 PyPI manylinux 预编译产物，版本领先 nixpkgs 的源码构建。
        mistralai-vibe-harness = pkgs.callPackage ./local-deriv/mistralai-vibe-harness.nix { };
        mistralai-otel-observability = pkgs.callPackage ./local-deriv/mistralai-otel-observability.nix { };
        opentelemetry-exporter-otlp-common =
          pkgs.callPackage ./local-deriv/opentelemetry-exporter-otlp-common.nix
            { };
        mistral-vibe = pkgs.callPackage ./local-deriv/mistral-vibe.nix { };
        vibe-desktop = pkgs.callPackage ./local-deriv/vibe-desktop.nix { };
        token-monitor = pkgs.callPackage ./local-deriv/token-monitor.nix { };
        computer-use-linux = pkgs.callPackage ./local-deriv/computer-use-linux.nix { };
        hypruse = pkgs.callPackage ./local-deriv/hypruse.nix { };
        material-gnome-theme = materialGnomeTheme;
        # 猫咪主题指针「普通的鼠标指针」V1.5 修复版；官方 Linux zip 随包入库，构建时裁剪尺寸档。
        cat-cursors = pkgs.callPackage ./local-deriv/cat-cursors.nix { };
        modernz-mpv = pkgs.callPackage ./local-deriv/modernz.nix { };
        scrolloverview = import ./local-deriv/hyprland-scroll-overview.nix {
          inherit pkgs;
          src = inputs.scrolloverview-src;
        };
        netease-cloud-music-web-player = import ./local-deriv/netease-cloud-music-web-player.nix {
          inherit pkgs;
        };
        strata = inputs.strata-nixpkgs.legacyPackages.${system}.strata;
        waypaper = pkgs.callPackage ./local-deriv/waypaper.nix { };
        ani-cli = pkgs.callPackage ./local-deriv/ani-cli.nix { };
        mcporter = pkgs.callPackage ./local-deriv/mcporter.nix { };
        lceda-pro = pkgs.callPackage ./local-deriv/lceda-pro.nix { };
      };

      checks.${system} =
        (import ./checks {
          inherit pkgs;
          nextkdeSync = inputs.self.packages.${system}.nextkde-sync-shell;
          homeManager = inputs.home-manager;
          host = inputs.self.nixosConfigurations.MechRevo-NixOS.config;
        })
        // {
          # Actual compilation catches plugin API drift when Hyprland is upgraded.
          hyprland-scrolloverview = inputs.self.packages.${system}.scrolloverview;
        };

      formatter.${system} = pkgs.nixfmt;

      devShells.${system}.packaging = pkgs.mkShellNoCC {
        packages = with pkgs; [
          binutils
          deadnix
          desktop-file-utils
          file
          fontconfig
          nix-init
          nix-update
          nixfmt
          nurl
          patchelf
          statix
        ];
      };

      nixosConfigurations."MechRevo-NixOS" = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = {
          inherit
            inputs
            materialGnomeTheme
            ;
        };
        modules = [
          ./host/default.nix
          inputs.sops-nix.nixosModules.sops
          inputs.home-manager.nixosModules.home-manager
          ./host/base/home-manager.nix
        ];
      };
    };
}
