{
  config,
  pkgs,
  inputs,
  ...
}:

let
  codexDesktop = inputs.codex-desktop-linux.packages.${pkgs.stdenv.hostPlatform.system}.codex-desktop;
  agentReach = pkgs.callPackage ../../local-deriv/agent-reach.nix { };
  opencli = pkgs.callPackage ../../local-deriv/opencli.nix { };
  mcporter = pkgs.callPackage ../../local-deriv/mcporter.nix { };
  dsh-x = pkgs.callPackage ../../local-deriv/dsh-x.nix { };
  mnemon = pkgs.callPackage ../../local-deriv/mnemon.nix { };
  computerUseLinux = pkgs.callPackage ../../local-deriv/computer-use-linux.nix { };
  hypruse = pkgs.callPackage ../../local-deriv/hypruse.nix { };
  # 上游最新版只发 PyPI manylinux wheel / AppImage，本地包直接装官方预编译产物。
  mistralVibe = pkgs.callPackage ../../local-deriv/mistral-vibe.nix { };
  vibeDesktop = pkgs.callPackage ../../local-deriv/vibe-desktop.nix { };
  grokBuildDesktop = pkgs.callPackage ../../local-deriv/grok-build-desktop.nix { };
in
{
  # DSH-X generates its CLI entry point outside the Nix store.
  home.sessionPath = [ "${config.xdg.configHome}/DSH/bin" ];

  home.packages = with pkgs; [
    codex
    codexDesktop
    # grok 关闭自更新；grok-bot 的 Electron wrapper 当前强制 --no-sandbox。
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.grok
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.grok-bot
    # 本地包：nixpkgs 的 code-cursor 仍是改名前的 3.27.22，这里装官方稳定版 3.35.19。
    grokBuildDesktop
    # 本地包：nixpkgs 的 mistral-vibe 是 3.2.2 源码构建，这里装官方 3.2.4 wheel。
    mistralVibe
    vibeDesktop
    pi-coding-agent
    paseo
    paseo.desktop
    antigravity-cli
    antigravity-hub
    agentReach
    opencli
    mcporter
    # DSH-X launcher: provides a host-native alternative to the Arch container.
    # It reads the same ~/.dsh (DSH_HOME) and web profile, and its
    # core layer updates through npm into ~/.config/DSH, so the store stays
    # read-only. Its wrapper provides a compatible Node runtime and pnpm;
    # `dsh plugin` forwards to pnpm inside the profile directory.
    dsh-x
    mnemon
    computerUseLinux
    hypruse
  ];

  # Pi 扩展按这个变量定位 Nix 提供的二进制，跳过 npm 包的联网下载。
  home.sessionVariables.COMPUTER_USE_LINUX_BIN = "${computerUseLinux}/bin/computer-use-linux";

  programs.yt-dlp.enable = true;

  # Keep the local workflow declarative; upstream's installer also installs tools
  # and registers a broader skill. Exa and credential files are intentionally absent.
  home.file.".agents/skills/agent-reach/SKILL.md".source = ./agent-reach/SKILL.md;
}
