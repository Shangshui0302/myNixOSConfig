{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

let
  runAfter = import ./run-after.nix lib;
  homeDir = config.home.homeDirectory;
  defaultWallpaper = ../../assets/nixos_logo.png;
  # The upstream HM module owns the package and links selected templates here.
  fcitxTemplateRoot = "${homeDir}/.config/matugen/templates/fcitx5-matugen-theme";

  # Matugen exposes both light and dark values for one image.  Keep one source
  # template and derive the two mode-specific variants at build time so the
  # runtime cache can be populated by a single image analysis.
  mkMatugenModeTemplate = mode: name: source:
    pkgs.runCommand "${name}-${mode}-matugen-template" { } ''
      ${pkgs.gnused}/bin/sed \
        -e 's/\.default\./.${mode}./g' \
        -e 's/__MATUGEN_MODE__/${mode}/g' ${source} > "$out"
    '';

  mkMatugenModeTemplates = mode: {
    # CLI requires a known name/flavour and variant; dynamic/default accepts
    # external colours, with content matching our Matugen scheme-content.
    caelestia = mkMatugenModeTemplate mode "caelestia-scheme" ./matugen/caelestia-scheme.json.tpl;
    hyprland = mkMatugenModeTemplate mode "hyprland-colors" ./matugen/hyprland-colors.lua.tpl;
    niri = mkMatugenModeTemplate mode "niri-colors" ./matugen/niri-colors.kdl.tpl;
    modernz = mkMatugenModeTemplate mode "modernz" ./matugen/modernz.conf.tpl;
    zellij = mkMatugenModeTemplate mode "zellij-theme" ./matugen/zellij-theme.kdl.tpl;
    papirus = mkMatugenModeTemplate mode "papirus-color" ./matugen/papirus-color.tpl;
    # Strata has no dark/light variant inside one theme file, so light and dark
    # are rendered as separate files of the same id; theme-apply publishes the
    # current mode's file.  It reloads themes only at startup.
    strata = mkMatugenModeTemplate mode "strata-theme" ./matugen/strata-theme.toml.tpl;
  };

  matugenModeTemplates = {
    light = mkMatugenModeTemplates "light";
    dark = mkMatugenModeTemplates "dark";
  };

  # btop runs in the dark Foot terminal, so it always consumes Matugen's dark palette.
  btopDarkTemplate = mkMatugenModeTemplate "dark" "btop-theme" ./matugen/btop.theme.tpl;
  # Yazi runs in the same dark Foot terminal and keeps a dark background while
  # its semantic accents follow the wallpaper palette.
  yaziDarkTemplate = mkMatugenModeTemplate "dark" "yazi-flavor" ./matugen/yazi-flavor.toml.tpl;
  # Neovim runs in the dark Foot terminal, so it always consumes Matugen's dark
  # palette for its dashboard, statusline, and subtle UI accents.
  nvimDarkTemplate = mkMatugenModeTemplate "dark" "nvim-colors" ./matugen/nvim-colors.lua.tpl;

  # Matugen writes here first.  The shell script copies a complete staging tree
  # into a content-addressed cache only after every template succeeded.
  matugenOutputRoot = "${homeDir}/.cache/wallpaper-colors/staging";

  papirusFolderApply = pkgs.writeShellScript "papirus-folder-apply" ''
    set -eu

    color="''${1:-}"
    [ -n "$color" ] || exit 0

    theme_dir="$HOME/.local/share/icons/Papirus-Matugen"
    if [ ! -f "$theme_dir/index.theme" ]; then
      mkdir -p "$theme_dir"
      cp -a ${pkgs.papirus-icon-theme}/share/icons/Papirus/. "$theme_dir/"
      chmod -R u+w "$theme_dir"
    fi

    papirus_identity="$(${pkgs.coreutils}/bin/basename "${pkgs.papirus-icon-theme}")"
    papirus_cache_dir="$HOME/.cache/wallpaper-colors/papirus/v1/$papirus_identity/$color"
    papirus_cache="$papirus_cache_dir/icon-theme.cache"
    mkdir -p "$papirus_cache_dir"

    # DISABLE_UPDATE_ICON_CACHE also skips papirus-folders' KDE cache cleanup.
    # Keep that invalidation, but avoid its full GTK cache scan on every color.
    ${pkgs.coreutils}/bin/rm -f \
      "$HOME/.cache/icon-cache.kcache" \
      "/var/tmp/kdecache-$USER/icon-cache.kcache" 2>/dev/null || true

    PATH="${pkgs.gtk3}/bin:$PATH" DISABLE_UPDATE_ICON_CACHE=1 \
      ${pkgs.papirus-folders}/bin/papirus-folders \
      -o -C "$color" -t "$theme_dir" >/dev/null 2>&1 || {
      echo "theme-apply: unable to set Papirus folder color '$color'" >&2
      exit 1
    }

    if [ -s "$papirus_cache" ]; then
      temporary="$(${pkgs.coreutils}/bin/mktemp "$theme_dir/.icon-theme.cache.XXXXXX")"
      ${pkgs.coreutils}/bin/cp -p "$papirus_cache" "$temporary"
      ${pkgs.coreutils}/bin/mv -f "$temporary" "$theme_dir/icon-theme.cache"
      printf '%s\n' cache-hit
      exit 0
    fi

    # A cache miss is intentionally the slow path.  Remove the previous
    # color's index so a failed rebuild cannot be mistaken for a valid cache.
    ${pkgs.coreutils}/bin/rm -f "$theme_dir/icon-theme.cache"
    ${pkgs.gtk3}/bin/gtk-update-icon-cache -qf "$theme_dir" >/dev/null 2>&1 || true
    if [ ! -s "$theme_dir/icon-theme.cache" ]; then
      echo "theme-apply: unable to rebuild Papirus GTK icon cache" >&2
      exit 1
    fi

    temporary="$(${pkgs.coreutils}/bin/mktemp "$papirus_cache_dir/.icon-theme.cache.XXXXXX")"
    ${pkgs.coreutils}/bin/cp -p "$theme_dir/icon-theme.cache" "$temporary"
    ${pkgs.coreutils}/bin/mv -f "$temporary" "$papirus_cache"
    printf '%s\n' cache-rebuild
  '';

  # Matugen exposes `closest_color` to post hooks, not to ordinary templates.
  # Record that resolved Papirus color during staging; the folder-link update
  # is performed later only when the active color actually changes.
  papirusFolderRecord = pkgs.writeShellScript "papirus-folder-record" ''
    set -eu

    output="''${1:-}"
    color="''${2:-}"
    [ -n "$output" ] && [ -n "$color" ] || exit 0
    output_dir="$(${pkgs.coreutils}/bin/dirname "$output")"
    mkdir -p "$output_dir"
    temporary="$(${pkgs.coreutils}/bin/mktemp "$output_dir/.papirus-color.XXXXXX")"
    printf '%s\n' "$color" > "$temporary"
    ${pkgs.coreutils}/bin/mv -f "$temporary" "$output"
  '';

  matugenConfig = pkgs.writeText "matugen-theme-cache.toml" ''
    [config]

    # All outputs go to a private staging tree.  theme-apply moves the complete
    # tree into a wallpaper-keyed cache after Matugen has rendered every file.
    [templates.caelestia-light]
    input_path = '${matugenModeTemplates.light.caelestia}'
    output_path = '${matugenOutputRoot}/light/caelestia/scheme.json'

    [templates.caelestia-dark]
    input_path = '${matugenModeTemplates.dark.caelestia}'
    output_path = '${matugenOutputRoot}/dark/caelestia/scheme.json'

    [templates.noctalia-dual]
    input_path = '${./matugen/noctalia-palette.json.tpl}'
    output_path = '${matugenOutputRoot}/dual/noctalia/palettes/matugen.json'

    [templates.hyprland-light]
    input_path = '${matugenModeTemplates.light.hyprland}'
    output_path = '${matugenOutputRoot}/light/hyprland.lua'

    [templates.hyprland-dark]
    input_path = '${matugenModeTemplates.dark.hyprland}'
    output_path = '${matugenOutputRoot}/dark/hyprland.lua'

    [templates.niri-light]
    input_path = '${matugenModeTemplates.light.niri}'
    output_path = '${matugenOutputRoot}/light/niri-colors.kdl'

    [templates.niri-dark]
    input_path = '${matugenModeTemplates.dark.niri}'
    output_path = '${matugenOutputRoot}/dark/niri-colors.kdl'

    [templates.zellij-light]
    input_path = '${matugenModeTemplates.light.zellij}'
    output_path = '${matugenOutputRoot}/light/zellij/theme.kdl'

    [templates.zellij-dark]
    input_path = '${matugenModeTemplates.dark.zellij}'
    output_path = '${matugenOutputRoot}/dark/zellij/theme.kdl'

    [templates.btop-dark]
    input_path = '${btopDarkTemplate}'
    output_path = '${matugenOutputRoot}/dark/btop.theme'

    [templates.yazi-dark]
    input_path = '${yaziDarkTemplate}'
    output_path = '${matugenOutputRoot}/dark/yazi/flavor.toml'

    [templates.strata-light]
    input_path = '${matugenModeTemplates.light.strata}'
    output_path = '${matugenOutputRoot}/light/strata/themes/matugen.toml'

    [templates.strata-dark]
    input_path = '${matugenModeTemplates.dark.strata}'
    output_path = '${matugenOutputRoot}/dark/strata/themes/matugen.toml'

    [templates.modernz-light]
    input_path = '${matugenModeTemplates.light.modernz}'
    output_path = '${matugenOutputRoot}/light/mpv/script-opts/modernz.conf'

    [templates.modernz-dark]
    input_path = '${matugenModeTemplates.dark.modernz}'
    output_path = '${matugenOutputRoot}/dark/mpv/script-opts/modernz.conf'

    [templates.nvim-colors-dark]
    input_path = '${nvimDarkTemplate}'
    output_path = '${matugenOutputRoot}/dark/nvim-colors.lua'

    [templates.gtk3-light]
    input_path = '${../../local-deriv/material-gnome/gtk3-light.tpl}'
    output_path = '${matugenOutputRoot}/dual/gtk3-light/colors.css'

    [templates.gtk3-dark]
    input_path = '${../../local-deriv/material-gnome/gtk3-dark.tpl}'
    output_path = '${matugenOutputRoot}/dual/gtk3-dark/colors.css'

    [templates.gtk4-dual]
    input_path = '${../../local-deriv/material-gnome/gtk4-dual.tpl}'
    output_path = '${matugenOutputRoot}/dual/gtk4/colors.css'

    [templates.papirus-folders-light]
    input_path = '${matugenModeTemplates.light.papirus}'
    output_path = '${matugenOutputRoot}/light/papirus-folder-color'
    colors_to_compare = [
        { name = "black",      color = "#4f4f4f" },
        { name = "blue",       color = "#5294e2" },
        { name = "bluegrey",   color = "#607d8b" },
        { name = "brown",      color = "#ae8e6c" },
        { name = "carmine",    color = "#a30002" },
        { name = "cyan",       color = "#00bcd4" },
        { name = "darkcyan",   color = "#45abb7" },
        { name = "deeporange", color = "#eb6637" },
        { name = "green",      color = "#87b158" },
        { name = "grey",       color = "#8e8e8e" },
        { name = "indigo",     color = "#5c6bc0" },
        { name = "magenta",    color = "#ca71df" },
        { name = "nordic",     color = "#81a1c1" },
        { name = "orange",     color = "#ee923a" },
        { name = "palebrown",  color = "#d1bfae" },
        { name = "paleorange", color = "#eeca8f" },
        { name = "pink",       color = "#f06292" },
        { name = "red",        color = "#e25252" },
        { name = "teal",       color = "#16a085" },
        { name = "violet",     color = "#7e57c2" },
        { name = "white",      color = "#e4e4e4" },
        { name = "yaru",       color = "#676767" },
        { name = "yellow",     color = "#f9bd30" }
    ]
    compare_to = "{{ colors.primary.light.hex }}"
    post_hook = '${papirusFolderRecord} ${matugenOutputRoot}/light/papirus-folder-color {{ closest_color }}'
    index = 1

    [templates.papirus-folders-dark]
    # Folder icons keep one wallpaper accent across light/dark mode changes;
    # otherwise the nearest Papirus name can oscillate on every toggle.
    input_path = '${matugenModeTemplates.light.papirus}'
    output_path = '${matugenOutputRoot}/dark/papirus-folder-color'
    colors_to_compare = [
        { name = "black",      color = "#4f4f4f" },
        { name = "blue",       color = "#5294e2" },
        { name = "bluegrey",   color = "#607d8b" },
        { name = "brown",      color = "#ae8e6c" },
        { name = "carmine",    color = "#a30002" },
        { name = "cyan",       color = "#00bcd4" },
        { name = "darkcyan",   color = "#45abb7" },
        { name = "deeporange", color = "#eb6637" },
        { name = "green",      color = "#87b158" },
        { name = "grey",       color = "#8e8e8e" },
        { name = "indigo",     color = "#5c6bc0" },
        { name = "magenta",    color = "#ca71df" },
        { name = "nordic",     color = "#81a1c1" },
        { name = "orange",     color = "#ee923a" },
        { name = "palebrown",  color = "#d1bfae" },
        { name = "paleorange", color = "#eeca8f" },
        { name = "pink",       color = "#f06292" },
        { name = "red",        color = "#e25252" },
        { name = "teal",       color = "#16a085" },
        { name = "violet",     color = "#7e57c2" },
        { name = "white",      color = "#e4e4e4" },
        { name = "yaru",       color = "#676767" },
        { name = "yellow",     color = "#f9bd30" }
    ]
    compare_to = "{{ colors.primary.light.hex }}"
    post_hook = '${papirusFolderRecord} ${matugenOutputRoot}/dark/papirus-folder-color {{ closest_color }}'
    index = 1

    [templates.fcitx5-highlight-light]
    input_path = '${fcitxTemplateRoot}/mellow-matugen/highlight.svg.tpl'
    output_path = '${matugenOutputRoot}/light/fcitx5/mellow-matugen/highlight.svg'

    [templates.fcitx5-highlight-dark]
    input_path = '${fcitxTemplateRoot}/mellow-matugen-dark/highlight.svg.tpl'
    output_path = '${matugenOutputRoot}/dark/fcitx5/mellow-matugen-dark/highlight.svg'

    [templates.fcitx5-colors-light]
    # fcitx5-gtk loads the first theme.conf as a complete file; it does not
    # merge a user-level color fragment with the Nix profile's base theme.
    input_path = '${fcitxTemplateRoot}/mellow-matugen/theme.conf.tpl'
    output_path = '${matugenOutputRoot}/light/fcitx5/mellow-matugen/theme.conf'

    [templates.fcitx5-colors-dark]
    input_path = '${fcitxTemplateRoot}/mellow-matugen-dark/theme.conf.tpl'
    output_path = '${matugenOutputRoot}/dark/fcitx5/mellow-matugen-dark/theme.conf'
  '';

  # Keep the fast mode-only path safe across Matugen/template upgrades.  It can
  # validate this identity without reading or hashing the current wallpaper.
  cacheIdentity = "theme-cache-v4|${pkgs.matugen}|${matugenConfig}|${toString inputs.fcitx5-matugen-theme}";

  themePython = pkgs.python3.withPackages (ps: [ ps.tomlkit ]);
  themeApply = pkgs.replaceVarsWith {
    name = "theme-apply";
    src = ./scripts/theme-apply.sh;
    isExecutable = true;
    postCheck = ''${pkgs.stdenv.shellDryRun} "$target"'';
    replacements = {
      inherit cacheIdentity matugenConfig papirusFolderApply;
      inherit (pkgs) runtimeShell;
      defaultWallpaper = "${defaultWallpaper}";
      themePython = "${themePython}/bin/python3";
      strataSelector = "${./scripts/select-strata-theme.py}";
      fcitxSelector = "${./scripts/select-fcitx-theme.py}";
      pkgs_coreutils = pkgs.coreutils;
      pkgs_darkman = pkgs.darkman;
      pkgs_diffutils = pkgs.diffutils;
      pkgs_fcitx5 = pkgs.fcitx5;
      pkgs_glib = pkgs.glib;
      pkgs_gnugrep = pkgs.gnugrep;
      pkgs_gnused = pkgs.gnused;
      pkgs_hyprland = pkgs.hyprland;
      pkgs_jq = pkgs.jq;
      pkgs_kdePackages_kconfig = pkgs.kdePackages.kconfig;
      pkgs_libnotify = pkgs.libnotify;
      pkgs_matugen = pkgs.matugen;
      pkgs_noctalia = config.programs.noctalia.package;
      pkgs_procps = pkgs.procps;
      pkgs_systemd = pkgs.systemd;
      pkgs_util_linux = pkgs.util-linux;
      pkgs_waypaper = pkgs.callPackage ../../local-deriv/waypaper.nix { };
    };
  };
in
{
  home.packages = [
    pkgs.matugen
    (pkgs.callPackage ../../local-deriv/darkman-icon.nix { })
  ];

  programs.fcitx5-matugen = {
    enable = true;
    themeSet = "both";
    style = "blur";
    installMatugenTemplates = true;
  };

  xdg.configFile."fish/completions/darkman.fish".source =
    "${pkgs.darkman}/share/fish/vendor_completions.d/darkman.fish";

  # Preserve the upstream Toggle darkman behavior and replace only its icon.
  xdg.desktopEntries.darkman = {
    name = "Toggle darkman";
    genericName = "Toggle dark mode";
    comment = "Toggle dark mode via darkman";
    exec = "darkman toggle";
    icon = "darkman";
    terminal = false;
    categories = [ "Settings" ];
    settings = {
      TryExec = "darkman";
      Keywords = "dark;light;colour-preference;theme;";
    };
  };

  # Fixed coordinates avoid Geoclue and proxy-dependent location. This small
  # static file doesn't need a YAML generator at build time.
  xdg.configFile."darkman/config.yaml".text = ''
    lat: 30.57
    lng: 104.07
    usegeoclue: false
    portal: true
  '';

  services.darkman = {
    enable = true;
    # Install only the hook; keep D-Bus activation with the system portal package.
    package = null;
    scripts."10-theme-apply" = themeApply;
  };
  home.file.".local/bin/theme-apply" = {
    source = themeApply;
    executable = true;
  };

  # Preserve the current all-dark installation on first migration only. Darkman
  # persists later choices in this file and Home Manager must not overwrite them.
  home.activation.setupDarkmanMode = runAfter "setupDarkmanMode" [ "writeBoundary" ] ''
    darkman_cache_dir="$HOME/.cache/darkman"
    darkman_mode_file="$darkman_cache_dir/mode.txt"
    if [ ! -e "$darkman_mode_file" ]; then
      mkdir -p "$darkman_cache_dir"
      printf '%s' dark > "$darkman_mode_file"
      chmod 600 "$darkman_mode_file"
    fi
  '';

  # Home Manager activation may refresh writable runtime assets (notably
  # Fcitx5 themes) from their immutable packages. Reconcile them with the
  # current Matugen cache after all links/runtime copies have been installed.
  home.activation.applyRuntimeTheme = runAfter "applyRuntimeTheme" [
    "writeBoundary"
    "linkGeneration"
    "installFcitx5MatugenRuntimeThemes"
    "setupMatugenGtkTheme"
    "setupDarkmanMode"
    "initializeWhiteSurQt"
  ] ''
    if [ -n "''${XDG_RUNTIME_DIR:-}" ] && [ -x "$HOME/.local/bin/theme-apply" ]; then
      mode="$(${pkgs.darkman}/bin/darkman get 2>/dev/null || true)"

      if [ "$mode" != "dark" ] && [ "$mode" != "light" ]; then
        mode="$(cat "$HOME/.cache/darkman/mode.txt" 2>/dev/null || printf '%s' dark)"
      fi

      "$HOME/.local/bin/theme-apply" "$mode"
    fi
  '';

}
