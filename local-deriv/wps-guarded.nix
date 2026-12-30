{
  symlinkJoin,
  wpsoffice-cn,
  bubblewrap,
  runtimeShell,
  coreutils,
}:

symlinkJoin {
  pname = "wps-guarded";
  inherit (wpsoffice-cn) version;
  paths = [ wpsoffice-cn ];
  postBuild = ''
    # 只移除包装层的链接，复用原包。
    rm "$out/share/mime/packages/custom-wps-office.xml"
    mkdir -p "$out/libexec"
    cat > "$out/libexec/wps-launch" <<'SH'
    #!${runtimeShell}
    set -eu
    app=''${0##*/}
    case "$app" in
      wpsdiagnostictool) exe=${wpsoffice-cn}/opt/kingsoft/wps-office/office6/wpsdiagnostictool ;;
      wps|wpp|et|wpspdf) exe=${wpsoffice-cn}/bin/$app ;;
      *) exit 64 ;;
    esac

    config=''${XDG_CONFIG_HOME:-$HOME/.config}
    data=''${XDG_DATA_HOME:-$HOME/.local/share}
    ${coreutils}/bin/mkdir -p "$config" "$data/mime" "$data/applications"
    defaults="$config/mimeapps.list"
    if [[ ! -e "$defaults" ]]; then
      ( set -C; : > "$defaults" ) || test -f "$defaults"
    fi

    # Hyprland 关闭 XWayland 二次缩放，其他会话沿用桌面设置。
    if [[ ''${XDG_CURRENT_DESKTOP:-} == *Hyprland* ]]; then
      export WPS_FORCED_DPI=''${WPS_FORCED_DPI:-120}
    fi
    exec ${bubblewrap}/bin/bwrap --dev-bind / / \
      --ro-bind "$defaults" "$defaults" \
      --ro-bind "$data/mime" "$data/mime" \
      --ro-bind "$data/applications" "$data/applications" \
      -- "$exe" "$@"
    SH
    chmod +x "$out/libexec/wps-launch"
    for app in wps wpp et wpspdf wpsdiagnostictool; do
      ln -sfn ../libexec/wps-launch "$out/bin/$app"
    done
    for desktop in "$out"/share/applications/wps-office-*.desktop; do
      sed -i -E -e '/^MimeType=/d' \
        -e "s|^Exec=([^ ]*/)?([^ ]+)|Exec=$out/bin/\\2|" "$desktop"
      test -x "$(sed -n 's/^Exec=\([^ ]*\).*/\1/p' "$desktop")"
    done
  '';
}
