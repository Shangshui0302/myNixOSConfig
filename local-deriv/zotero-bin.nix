{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  patchelfUnstable,
  wrapGAppsHook3,
  copyDesktopItems,
  makeDesktopItem,
  adwaita-icon-theme,
  alsa-lib,
  curl,
  dbus,
  dbus-glib,
  fontconfig,
  freetype,
  gtk3,
  libGL,
  libva,
  libx11,
  libxcb,
  libxcomposite,
  libxcursor,
  libxdamage,
  libxext,
  libxfixes,
  libxi,
  libxrandr,
  libxrender,
  libxtst,
  pciutils,
  pipewire,
  speechd-minimal,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "zotero-bin";
  version = "10.0.10";

  # Official prebuilt Linux tarball avoids local npm/JS rebuilds when nixpkgs'
  # source zotero derivation misses cache.nixos.org due to its unfree/EOL runtime.
  src = fetchurl {
    url = "https://download.zotero.org/client/release/${finalAttrs.version}/Zotero-${finalAttrs.version}_linux-x86_64.tar.xz";
    hash = "sha256-Ky+/MAsyZOYqistdlEaWABw/9mMZNGIM5fC5Yh6FNU0=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    patchelfUnstable
    wrapGAppsHook3
    copyDesktopItems
  ];

  buildInputs = [
    adwaita-icon-theme
    alsa-lib
    dbus
    dbus-glib
    fontconfig
    freetype
    gtk3
    libx11
    libxcb
    libxcomposite
    libxcursor
    libxdamage
    libxext
    libxfixes
    libxi
    libxrandr
    libxrender
    libxtst
    stdenv.cc.cc.lib
  ];

  runtimeDependencies = [
    curl
    pciutils
    libva.out
  ];

  appendRunpaths = [
    "${pipewire}/lib"
  ];

  # Preserve Mozilla runtime relocation layout when patching bundled ELF files.
  patchelfFlags = [ "--no-clobber-old-sections" ];

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  desktopItems = [
    (makeDesktopItem {
      name = "zotero";
      exec = "zotero -url %U";
      icon = "zotero";
      comment = finalAttrs.meta.description;
      desktopName = "Zotero";
      genericName = "Reference Management";
      categories = [
        "Office"
        "Database"
      ];
      startupNotify = true;
      mimeTypes = [
        "text/plain"
        "x-scheme-handler/zotero"
        "application/x-research-info-systems"
        "text/x-research-info-systems"
        "text/ris"
        "application/x-endnote-refer"
        "application/x-inst-for-Scientific-info"
        "application/mods+xml"
        "application/rdf+xml"
        "application/x-bibtex"
        "text/x-bibtex"
        "application/marc"
        "application/vnd.citationstyles.style+xml"
      ];
      extraConfig = {
        X-GNOME-SingleWindow = "true";
      };
    })
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib/zotero" "$out/bin"
    cp -r . "$out/lib/zotero/"
    ln -s ../lib/zotero/zotero "$out/bin/zotero"

    for size in 32 64 128; do
      install -Dm444 "icons/icon''${size}.png" \
        "$out/share/icons/hicolor/''${size}x''${size}/apps/zotero.png"
    done
    install -Dm444 "icons/symbolic.svg" \
      "$out/share/icons/hicolor/scalable/apps/zotero-symbolic.svg"

    runHook postInstall
  '';

  preFixup = ''
    gappsWrapperArgs+=(--suffix LD_LIBRARY_PATH : ${
      lib.makeLibraryPath [
        libGL
        pciutils
        speechd-minimal
      ]
    })
  '';

  meta = {
    homepage = "https://www.zotero.org";
    description = "Collect, organize, cite, and share your research sources";
    changelog = "https://www.zotero.org/support/changelog";
    mainProgram = "zotero";
    license = [
      lib.licenses.agpl3Only
      lib.licenses.mpl20
    ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
  };
})
