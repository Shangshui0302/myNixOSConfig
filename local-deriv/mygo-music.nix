{
  lib,
  stdenv,
  fetchurl,
  makeWrapper,
  autoPatchelfHook,
  imagemagick,
  glib,
  gtk3,
  gtk-layer-shell,
  gsettings-desktop-schemas,
  hicolor-icon-theme,
  gdk-pixbuf,
  webkitgtk_4_1,
  libayatana-appindicator,
  libsecret,
  libGL,
  libxkbcommon,
  wayland,
  libx11,
  libxcursor,
  libxi,
  libxrandr,
  libpulseaudio,
  alsa-lib,
}:

let
  version = "0.1.27";

  # The release binary is cgo-less: libc/libdl/libpthread are its only ELF
  # NEEDED entries. GTK, GDK, layer-shell, tray indicator, libsecret,
  # X11/Wayland and ALSA/Pulse are opened at runtime with purego/dlopen, so
  # autoPatchelfHook cannot resolve them and they must arrive through
  # LD_LIBRARY_PATH. Podcast captions pull sherpa-onnx shared objects into the
  # user data dir at runtime, which need libstdc++ from stdenv.cc.cc.lib.
  runtimeLibs = [
    glib
    gtk3
    gtk-layer-shell
    gdk-pixbuf
    webkitgtk_4_1
    libayatana-appindicator
    libsecret
    libGL
    libxkbcommon
    wayland
    libx11
    libxcursor
    libxi
    libxrandr
    libpulseaudio
    alsa-lib
    stdenv.cc.cc.lib
  ];
in
stdenv.mkDerivation {
  pname = "mygo-music";
  inherit version;

  # Upstream ships no flake, and go.mod requires `go 1.27.3` while the pinned
  # nixpkgs only provides Go 1.26.10, so the prebuilt Linux tarball is packaged
  # instead of a buildGoModule output. aarch64 assets exist but are unverified.
  src = fetchurl {
    url = "https://github.com/egoist/mygo-music/releases/download/v${version}/mygo-music-${version}-linux-amd64.tar.gz";
    hash = "sha256-QIt7jaCBLZ3rFHHhbFapbGjytKaGgVCJF50ICjA5LI0=";
  };

  # The archive has no top-level directory.
  sourceRoot = ".";

  nativeBuildInputs = [
    makeWrapper
    autoPatchelfHook
    imagemagick
  ];

  buildInputs = [ stdenv.cc.cc.lib ];

  installPhase = ''
    runHook preInstall

    # Both PNGs in the archive are 1024x1024. The hidden .mygo-files manifest
    # belongs next to the binary, so copy the tree verbatim instead of globbing.
    mkdir -p $out/lib/mygo-music
    cp -a . $out/lib/mygo-music/

    # Upstream Exec is the bare `mygo-music %U`, which resolves through PATH.
    install -Dm644 mygo-music.desktop $out/share/applications/mygo-music.desktop
    install -Dm644 mygo-music.png \
      $out/share/icons/hicolor/1024x1024/apps/mygo-music.png

    # The Linux tarball only ships 1024x1024 PNGs. Keep the original and add
    # the standard hicolor sizes scanned by Noctalia and other launchers.
    magick mygo-music.png -resize 512x512 mygo-music-512.png
    install -Dm644 mygo-music-512.png \
      $out/share/icons/hicolor/512x512/apps/mygo-music.png
    magick mygo-music.png -resize 256x256 mygo-music-256.png
    install -Dm644 mygo-music-256.png \
      $out/share/icons/hicolor/256x256/apps/mygo-music.png

    makeWrapper $out/lib/mygo-music/mygo-music $out/bin/mygo-music \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}" \
      --set GDK_PIXBUF_MODULE_FILE "${gdk-pixbuf}/lib/gdk-pixbuf-2.0/2.10.0/loaders.cache" \
      --suffix XDG_DATA_DIRS : "${
        lib.makeSearchPath "share" [
          gtk3
          gsettings-desktop-schemas
          hicolor-icon-theme
        ]
      }"

    # Plugin CLIs (ffmpeg, yt-dlp, deno) are intentionally taken from the user
    # environment instead of enlarging the package closure.
    runHook postInstall
  '';

  meta = {
    description = "Native desktop music player extended with plugins";
    homepage = "https://github.com/egoist/mygo-music";
    license = lib.licenses.agpl3Only;
    platforms = [ "x86_64-linux" ];
    mainProgram = "mygo-music";
  };
}
